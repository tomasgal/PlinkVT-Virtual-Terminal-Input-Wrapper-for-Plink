using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

// Independent launcher. No Plink source or binary is modified.
internal static class PlinkVT
{
    private const uint ProcessedInput = 1, LineInput = 2, EchoInput = 4, VTInput = 0x200;
    [DllImport("kernel32.dll")] private static extern IntPtr GetStdHandle(int id);
    [DllImport("kernel32.dll", SetLastError = true)] private static extern bool GetConsoleMode(IntPtr handle, out uint mode);
    [DllImport("kernel32.dll", SetLastError = true)] private static extern bool SetConsoleMode(IntPtr handle, uint mode);
    [DllImport("kernel32.dll", ExactSpelling = true)] private static extern IntPtr GetCommandLineW();

    // Windows executable name (argv[0]) is followed by the unmodified argument tail.
    internal static string ArgumentTail(string commandLine)
    {
        int i = 0;
        bool quoted = false;
        while (i < commandLine.Length)
        {
            char c = commandLine[i];
            if (c == '"') quoted = !quoted;
            else if (!quoted && (c == ' ' || c == '\t')) break;
            i++;
        }
        while (i < commandLine.Length && (commandLine[i] == ' ' || commandLine[i] == '\t')) i++;
        return commandLine.Substring(i);
    }

    internal enum InputPolicy { PassThrough, Delayed, Batch }

    // Recognise a conservative subset of shell-session command lines. Never
    // rewrite the original command line or inspect saved-session credentials.
    // Unknown options, remote commands and ambiguous forms pass through.
    internal static InputPolicy Classify(string[] args)
    {
        bool tty = false, batch = false, loaded = false, host = false;
        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            switch (arg)
            {
                case "-t": tty = true; break;
                case "-batch": batch = true; break;
                case "-ssh": case "-v": case "-C": case "-4": case "-6":
                case "-agent": case "-noagent": case "-A": case "-a":
                case "-X": case "-x": case "-share": case "-noshare":
                case "-2": case "-no-antispoof":
                    break;
                case "-load":
                    if (loaded || host || ++i >= args.Length || args[i].Length == 0)
                        return InputPolicy.PassThrough;
                    loaded = true;
                    break;
                case "-P": case "-l": case "-i": case "-pw": case "-pwfile":
                case "-hostkey": case "-proxycmd": case "-L": case "-R": case "-D":
                    if (++i >= args.Length) return InputPolicy.PassThrough;
                    break;
                default:
                    // Limit the recognised grammar to options before a final host,
                    // or options around -load with no positional remote command.
                    if (arg.Length == 0 || arg[0] == '-' || loaded || host || i != args.Length - 1)
                        return InputPolicy.PassThrough;
                    host = true;
                    break;
            }
        }
        if (!tty || (!loaded && !host)) return InputPolicy.PassThrough;
        return batch ? InputPolicy.Batch : InputPolicy.Delayed;
    }

    private static void OnCancel(object sender, ConsoleCancelEventArgs e)
    {
        // The child has its own console control handler. Keep this launcher
        // alive so that it can wait for the child and restore the console mode.
        if (e.SpecialKey == ConsoleSpecialKey.ControlC) e.Cancel = true;
    }

    private static int Main(string[] args)
    {
        string executable = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "upstream", "plink.exe");
        if (!File.Exists(executable))
        {
            Console.Error.WriteLine("PlinkVT: upstream/plink.exe is missing. Run the installer.");
            return 127;
        }
        IntPtr input = GetStdHandle(-10);
        uint original = 0, unused;
        InputPolicy policy = Classify(args);
        bool useVT = policy != InputPolicy.PassThrough && Environment.GetEnvironmentVariable("PLINKVT_DISABLE") != "1" && !Console.IsInputRedirected && !Console.IsOutputRedirected && !Console.IsErrorRedirected
            && GetConsoleMode(input, out original) && GetConsoleMode(GetStdHandle(-11), out unused);
        bool restore = false, handler = false;
        int updates = 0;
        try
        {
            if (useVT)
            {
                Console.CancelKeyPress += OnCancel;
                handler = true;
            }
            var start = new ProcessStartInfo();
            start.FileName = executable;
            start.Arguments = ArgumentTail(Marshal.PtrToStringUni(GetCommandLineW()));
            start.UseShellExecute = false;
            // No redirection or decoding: inherit the calling console/streams.
            using (Process child = Process.Start(start))
            {
                if (child == null) throw new InvalidOperationException("Could not start Plink.");
                if (!useVT)
                {
                    child.WaitForExit();
                    return child.ExitCode;
                }
                restore = true;
                // Batch mode suppresses authentication prompts. The raw console
                // mode alone cannot prove authentication is complete. For the
                // original non-batch workflow retain the accepted delay.
                var elapsed = Stopwatch.StartNew();
                while (!child.WaitForExit(200))
                {
                    if (policy == InputPolicy.Delayed && elapsed.ElapsedMilliseconds < 8000) continue;
                    uint current;
                    if (!GetConsoleMode(input, out current)) continue;
                    if ((current & (LineInput | EchoInput)) != 0) continue;
                    // In batch mode wait for Plink to select its raw input mode,
                    // rather than changing the interactive parent shell's mode.
                    if (policy == InputPolicy.Batch && current != ProcessedInput && current != VTInput) continue;
                    uint target = (current | VTInput) & ~ProcessedInput;
                    if (target != current && SetConsoleMode(input, target)) updates++;
                }
                return child.ExitCode;
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("PlinkVT: " + ex.Message);
            return 1;
        }
        finally
        {
            if (restore && !SetConsoleMode(input, original))
                Console.Error.WriteLine("PlinkVT: unable to restore original console input mode.");
            if (handler) Console.CancelKeyPress -= OnCancel;
            if (useVT && Environment.GetEnvironmentVariable("PLINKVT_DEBUG") == "1")
                Console.Error.WriteLine("PlinkVT: VT input mode changes = " + updates);
        }
    }
}
