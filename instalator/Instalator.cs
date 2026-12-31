// Instalator w jednym pliku: rozpakowuje dołączone skrypty do folderu tymczasowego i otwiera okno (okno.ps1).
// Kompilowany kompilatorem z .NET Framework (jest w każdym Windowsie), więc składnia C# 5.
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

static class Instalator
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = Path.Combine(Path.GetTempPath(), "silksong-mody-" + Guid.NewGuid().ToString("N").Substring(0, 8));
        try
        {
            Directory.CreateDirectory(dir);
            using (Stream payload = Assembly.GetExecutingAssembly().GetManifestResourceStream("paczka.zip"))
            using (ZipArchive zip = new ZipArchive(payload, ZipArchiveMode.Read))
                zip.ExtractToDirectory(dir);
            StringBuilder line = new StringBuilder("-NoProfile -STA -ExecutionPolicy Bypass -File \"" + Path.Combine(dir, "okno.ps1") + "\"");
            foreach (string a in args) line.Append(" \"" + a.TrimEnd('\\').Replace("\"", "") + "\"");
            ProcessStartInfo start = new ProcessStartInfo("powershell.exe", line.ToString());
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.RedirectStandardError = true;
            using (Process p = Process.Start(start))
            {
                string error = p.StandardError.ReadToEnd();
                p.WaitForExit();
                if (p.ExitCode != 0) throw new Exception(error);
                return 0;
            }
        }
        catch (Exception e)
        {
            MessageBox.Show("Instalator nie mógł się otworzyć.\n\n" + e.Message + "\n\nMody możesz też pobrać osobno ze strony projektu.", "Mody do Silksonga", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        finally
        {
            try { Directory.Delete(dir, true); } catch { }
        }
    }
}
