using System;
using System.Text;
internal static class Fixture
{
    private static int Main(string[] args)
    {
        Console.OutputEncoding = new UTF8Encoding(false);
        foreach (string arg in args) Console.WriteLine(Convert.ToBase64String(Encoding.UTF8.GetBytes(arg)));
        Console.WriteLine("stdin=" + Convert.ToBase64String(Encoding.UTF8.GetBytes(Console.In.ReadToEnd())));
        Console.Error.WriteLine("fixture-stderr");
        return 23;
    }
}
