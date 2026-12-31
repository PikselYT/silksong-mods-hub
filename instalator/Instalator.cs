// Instalator w jednym pliku: rozpakowuje dołączone skrypty do folderu tymczasowego i otwiera okno (okno.ps1).
// Kompilowany kompilatorem z .NET Framework (jest w każdym Windowsie), więc składnia C# 5.
using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("Silksong Mods")]
[assembly: AssemblyProduct("Silksong Mods")]
[assembly: AssemblyCompany("PikselYT")]
[assembly: AssemblyVersion("1.0.0.0")]

static class Instalator
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = Path.Combine(Path.GetTempPath(), "silksong-mods-hub-" + Guid.NewGuid().ToString("N").Substring(0, 8));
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
            bool polish = System.Globalization.CultureInfo.CurrentCulture.TwoLetterISOLanguageName == "pl";
            MessageBox.Show((polish ? "Instalator nie mógł się otworzyć." : "The installer could not open.") + "\n\n" + e.Message + "\n\n" + (polish ? "Mody możesz też pobrać osobno ze strony projektu." : "You can also download the mods separately from the project page."), polish ? "Mody do Silksonga" : "Silksong Mods", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        finally
        {
            try { Directory.Delete(dir, true); } catch { }
        }
    }
}
