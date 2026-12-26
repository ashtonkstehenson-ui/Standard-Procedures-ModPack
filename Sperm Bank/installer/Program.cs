using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Cash Run + Sperm Bank")]
[assembly: AssemblyProduct("Standard Procedures Mods")]
[assembly: AssemblyVersion("1.2.0.0")]

internal static class Package {
    internal const string Title = "Cash Run + Sperm Bank";
    internal const string GameExe = "Standard_Procedures.exe";
    const string Marker = "; Cash Run + Sperm Bank 1.2.0";
    static readonly UTF8Encoding Utf8 = new UTF8Encoding(false);
    static readonly string Home = AppDomain.CurrentDomain.BaseDirectory;
    internal static string Source, Root, Desktop;
    internal static bool Ready, Test;
    internal static int Result = 1;
    static readonly Dictionary<string, string> GameFiles = new Dictionary<string, string> {
        {"Standard_Procedures.exe", "207D3CE20528B82A45FEC2302B11E8E4949BC0E2657B1F08350097A3DC34409C"},
        {"Standard_Procedures.pck", "5B502A374C48D76CCC5DEA01EA95563EF97E12602E9D4F0D2C01AA4BF6E0A2B3"},
        {"libdd3d.windows.template_release.x86_64.dll", "C2DAA6BA64696F1B5AEBD84E19331FBDFA31CE8745F48203B6F2E628507D7043"},
        {"libgodotsteam.windows.template_release.x86_64.dll", "176A0CC3B9C8E0F29C58126A98F0ED28EB772D0C859AAA8F894011BD54C94873"},
        {"steam_api64.dll", "8DE54D32508E216C9135B8BF025749243D44E404C1C22A8E5FE35ACECABE7A9C"}
    };
    static bool HasGame(string p) {
        return !String.IsNullOrWhiteSpace(p) && File.Exists(Path.Combine(p, GameExe));
    }
    static string FindSteamGame() {
        const string key = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 3585490";
        foreach (var view in new[] {RegistryView.Registry64, RegistryView.Registry32}) {
            using (var hive = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, view))
            using (var game = hive.OpenSubKey(key)) {
                string candidate = game == null ? null : game.GetValue("InstallLocation") as string;
                if (HasGame(candidate)) return candidate;
            }
        }
        var library = new List<string>();
        foreach (string root in new[] {
            Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam","SteamPath",null) as string,
            Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Valve\Steam","InstallPath",null) as string
        }) {
            if (String.IsNullOrWhiteSpace(root)) continue;
            library.Add(root);
            foreach (string dir in new[]{"steamapps","config"}) {
                string vdf = Path.Combine(root,dir,"libraryfolders.vdf");
                if (!File.Exists(vdf)) continue;
                foreach (string line in File.ReadLines(vdf)) {
                    Match m = Regex.Match(line, @"^\s*""path""\s+""([^""]+)""");
                    if (m.Success) library.Add(m.Groups[1].Value.Replace(@"\\", @"\"));
                }
            }
        }
        foreach (string root in library) {
            string candidate = Path.Combine(root,@"steamapps\common\Standard Procedures");
            if (HasGame(candidate)) return candidate;
        }
        return "";
    }

    static void Regular(string path) {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Unexpected link at " + path);
    }
    static bool Valid(string path, string expected) {
        if (!File.Exists(path)) return false;
        Regular(path);
        using (var hash = SHA256.Create())
        using (var f = File.OpenRead(path))
            return BitConverter.ToString(hash.ComputeHash(f)).Replace("-","") == expected;
    }
    static Stream Resource(string name) {
        return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
    }
    static Dictionary<string,string> Manifest() {
        var files = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        using (var reader = new StreamReader(Resource("files"))) {
            string line;
            while ((line = reader.ReadLine()) != null) {
                if (line.Length == 0) continue;
                if (!Regex.IsMatch(line, @"^[0-9A-F]{64}  [A-Za-z0-9_ +.-][A-Za-z0-9_ ./+-]+$") || line.Contains(".."))
                    throw new InvalidDataException("Invalid release contents.");
                files.Add(line.Substring(66),line.Substring(0,64));
            }
        }
        if (!files.ContainsKey("Local/scene.bin") || !files.ContainsKey("mod/register.gd") ||
            !files.ContainsKey("Cash Run/mod/register.gd") || !files.ContainsKey("tools/standalone.gd") || files.Count < 140)
            throw new InvalidDataException("Incomplete release.");
        return files;
    }
    static void CheckFiles(string dir, Dictionary<string,string> files) {
        Regular(dir);
        foreach (var pair in files) {
            string path = Path.Combine(dir,pair.Key);
            if (!Valid(path,pair.Value))
                throw new IOException("Missing or changed " + pair.Key + ". Extract the complete release or move the old folder aside and reinstall.");
        }
    }
#if SETUP
    static void Unpack(Dictionary<string,string> files) {
        string parent = Path.GetDirectoryName(Root);
        Directory.CreateDirectory(parent);
        Regular(parent);
        string temp = Path.Combine(parent, ".staging-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(temp);
        try {
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            using (var zip = new ZipArchive(Resource("bundle"),ZipArchiveMode.Read)) {
                string prefix = Title + "/";
                foreach (var item in zip.Entries) {
                    if (!item.FullName.StartsWith(prefix,StringComparison.Ordinal))
                        throw new InvalidDataException("Unexpected package folder.");
                    string name = item.FullName.Substring(prefix.Length);
                    if (!files.ContainsKey(name) || !seen.Add(name))
                        throw new InvalidDataException("Unexpected package file.");
                    string path = Path.Combine(temp,name);
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    item.ExtractToFile(path);
                }
            }
            CheckFiles(temp,files);
            Directory.Move(temp,Root);
        } finally {
            if (Directory.Exists(temp)) Directory.Delete(temp,true);
        }
    }

    static void Shortcut() {
        Directory.CreateDirectory(Desktop);
        string path = Path.Combine(Desktop, Title + ".lnk");
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        dynamic link = shell.CreateShortcut(path);
        string target = Path.Combine(Root, "Play.exe");
        if (File.Exists(path)) {
            Regular(path);
            if (!String.Equals((string)link.TargetPath, target, StringComparison.OrdinalIgnoreCase))
                throw new IOException("A different shortcut already uses this name. Clear the shortcut option or rename it.");
        }
        link.TargetPath = target;
        link.Arguments = "";
        link.WorkingDirectory = Root;
        link.Description = "Open Standard Procedures with both mods enabled.";
        link.Save();
    }
#endif

    static string GamePath { get { return Path.Combine(Root, "Game"); } }
    static void PrepareGame() {
        string cfg = Path.Combine(GamePath, "override.cfg");
        string normalized = Path.GetFullPath(Root).TrimEnd('\\').Replace('\\','/');
        string config = String.Join("\r\n", new[] {
            Marker, "[application]", "run/flush_stdout_on_print=true",
            "config/name=\"Standard Procedures - Bank Raid\"", "[autoload]",
            "BankRaid=\"*" + normalized + "/mod/register.gd\"",
            "CashRun=\"*" + normalized + "/Cash Run/mod/register.gd\"",
            "StandalonePreviews=\"*" + normalized + "/tools/standalone.gd\"", ""
        });
        if (Directory.Exists(GamePath)) {
            Regular(GamePath);
            if (!File.Exists(cfg)) throw new IOException("The Game folder is already in use. Extract into a new folder.");
            Regular(cfg);
            using (var r = File.OpenText(cfg))
                if (r.ReadLine() != Marker) throw new IOException("Unrecognized Game folder. Choose a clean folder.");
        } else {
            Directory.CreateDirectory(GamePath);
            using (var f = new FileStream(cfg, FileMode.CreateNew, FileAccess.Write))
            using (var w = new StreamWriter(f,Utf8)) w.Write(config);
        }
        foreach (var pair in GameFiles) {
            string path = Path.Combine(GamePath,pair.Key);
            if (!File.Exists(path)) {
                string temp = path + "." + Guid.NewGuid().ToString("N") + ".part";
                try {
                    File.Copy(Path.Combine(Source,pair.Key),temp,false);
                    File.Move(temp,path);
                } finally {
                    if (File.Exists(temp)) File.Delete(temp);
                }
            }
            if (!Valid(path,pair.Value))
                throw new IOException("Unexpected copy of " + pair.Key + ". Move the mod's Game folder aside and try again.");
        }
        if (File.ReadAllText(cfg) != config) {
            string temp = cfg + "." + Guid.NewGuid().ToString("N") + ".tmp";
            File.WriteAllText(temp,config,Utf8);
            File.Replace(temp,cfg,null);
        }
    }

    internal static void Prepare(bool shortcut, Action<string> status) {
        if (!HasGame(Source)) throw new IOException("Choose the Steam folder containing Standard_Procedures.exe.");
        Source = Path.GetFullPath(Source);
        if (Path.GetFullPath(Root).TrimEnd('\\').StartsWith(Source.TrimEnd('\\') + "\\",StringComparison.OrdinalIgnoreCase) ||
            Path.GetFullPath(Root).TrimEnd('\\').Equals(Source.TrimEnd('\\'),StringComparison.OrdinalIgnoreCase))
            throw new IOException("Keep the mods in a separate folder outside the Steam game.");
        // A separate installation can be prepared without touching an active
        // copy. Launch still requires all other game windows to be closed.
        foreach (Process game in Process.GetProcessesByName("Standard_Procedures")) {
            using (game) {
                if (String.Equals(game.MainModule.FileName,Path.Combine(GamePath,GameExe),
                                  StringComparison.OrdinalIgnoreCase))
                    throw new IOException("Close this copy of Standard Procedures before continuing.");
            }
        }
        status("Checking your Steam files...");
        foreach (var pair in GameFiles)
            if (!Valid(Path.Combine(Source,pair.Key),pair.Value))
                throw new IOException("Check " + pair.Key + ". This release needs the original Windows Steam build 27664263 (1.0.8).");
        status("Checking Cash Run and the complete Sperm Bank map...");
        var files = Manifest();
#if SETUP
        if (!Directory.Exists(Root)) Unpack(files);
        else CheckFiles(Root,files);
#else
        CheckFiles(Root,files);
#endif
        status("Preparing a separate copy of Standard Procedures...");
        PrepareGame();
#if SETUP
        if (shortcut) Shortcut();
#endif
        Result = 0;
        Ready = true;
    }

    internal static void Launch() {
        if (!Ready) throw new InvalidOperationException("Verify the installation first.");
        if (Process.GetProcessesByName("Standard_Procedures").Length != 0)
            throw new IOException("Close Standard Procedures and try again.");
        if (Process.GetProcessesByName("steam").Length == 0)
            throw new IOException("Start Steam and sign in before you play.");
        var psi = new ProcessStartInfo(Path.Combine(GamePath, GameExe));
        psi.WorkingDirectory = GamePath;
        psi.UseShellExecute = false;
        Process.Start(psi);
    }
    [STAThread]
    public static int Main(string[] args) {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        bool check = false, skipShortcut = false;
        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        Desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
        try {
            for (int i=0;i<args.Length;i++) {
                switch (args[i]) {
                case "--game-dir": Source = Path.GetFullPath(args[++i]); break;
                case "--test-root":
                    var testDir = Path.GetFullPath(args[++i]);
                    Test = true;
                    local = Path.Combine(testDir,"Local");
                    Desktop = Path.Combine(testDir,"Desktop");
                    break;
                case "--prepare-only": check = true; break;
                case "--no-shortcut": skipShortcut = true; break;
                default: throw new ArgumentException("Unexpected option " + args[i]);
                }
            }
#if SETUP
            Root = Path.Combine(local, "Standard Procedures Mods", Title, "1.2.0");
#else
            Root = Home.TrimEnd('\\');
#endif
            if (Source == null) {
                try { Source = FindSteamGame(); } catch { Source = ""; }
            }
            if (check) {
                Prepare(!skipShortcut && Test,delegate(string s) {Console.WriteLine(s);});
            } else {
                Application.Run(new Window(!skipShortcut));
            }
            return Result;
        } catch (Exception ex) {
            if (check) Console.Error.WriteLine(ex.Message);
            else MessageBox.Show(ex.Message,Title,MessageBoxButtons.OK,MessageBoxIcon.Error);
            return 1;
        }
    }
}
