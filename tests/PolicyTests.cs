using System;
internal static class PolicyTests
{
    private static void Check(PlinkVT.InputPolicy expected, params string[] args)
    {
        if (PlinkVT.Classify(args) != expected)
            throw new Exception("Unexpected classification: " + String.Join(" ", args));
    }
    private static int Main()
    {
        var pass = PlinkVT.InputPolicy.PassThrough;
        var delay = PlinkVT.InputPolicy.Delayed;
        var fast = PlinkVT.InputPolicy.Batch;
        Check(delay, "-t", "-ssh", "server.example");
        Check(delay, "-ssh", "-t", "-load", "test", "-pwfile", "test.txt");
        Check(fast, "-load", "test", "-batch", "-ssh", "-t", "-pwfile", "test.txt");
        Check(fast, "-ssh", "-batch", "-t", "server.example");
        Check(pass, "-ssh", "-pwfile", "-t", "server.example");
        Check(pass, "-t", "-T", "server.example");
        Check(pass, "-t", "-N", "server.example");
        Check(pass, "-t", "-nc", "example:22", "server.example");
        Check(pass, "-t", "-m", "command.txt", "server.example");
        Check(pass, "-t", "-raw", "server.example");
        Check(pass, "-t", "-V");
        Check(pass, "-t", "--help");
        Check(pass, "-t", "server.example", "echo", "-t");
        Check(pass, "server.example", "-t");
        Check(pass, "-load", "test", "-t", "echo");
        Check(pass, "-t", "-load");
        Check(pass, "-t", "-unknown", "server.example");
        Check(pass, "-t");
        Console.WriteLine("PASS: Conservative VT argument classification (18 cases)");
        return 0;
    }
}
