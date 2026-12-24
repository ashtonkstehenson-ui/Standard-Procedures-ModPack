using System;
using System.IO;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Collections.Generic;
using System.Diagnostics;
using System.Reflection;
using System.Windows.Forms;

// The only trust anchor for downloaded code is the public release key embedded
// at build time. Network requests, paths and game activation are separate steps.
internal sealed class UpdateIndex {
    internal sealed class Entry {
        internal string Hash, Name;
        internal long Size, Packed, Offset;
        internal bool Deflated;
        internal string Reuse;
        internal bool InflateScene, Embedded;
    }
    internal readonly List<Entry> Files = new List<Entry>();
    internal readonly Dictionary<string,Entry> Lookup = new Dictionary<string,Entry>(StringComparer.OrdinalIgnoreCase);
    internal string Version, ArchiveHash;
    internal long ArchiveSize, Total;
    internal byte[] Signed;
    static long Number(string n) {
        long v;
        if (!long.TryParse(n,System.Globalization.NumberStyles.None,System.Globalization.CultureInfo.InvariantCulture,out v))
            throw new InvalidDataException("Invalid update size.");
        return v;
    }
    internal static bool ValidName(string name) {
        if(name.Length > 180 || !Regex.IsMatch(name,@"\A[A-Za-z0-9_ +./-]+\z") ||
            name.Contains("..") || Regex.IsMatch(name,@"\A(?:Game|Updates|SPDoubleStitch)(?:/|$)",RegexOptions.IgnoreCase)) return false;
        foreach (string part in name.Split('/')) {
            if (part.Length==0 || part!=part.Trim() || part[0]=='.' || part.EndsWith(".") ||
                Regex.IsMatch(part,@"^(?:nul|aux|con|prn|com[0-9]|lpt[0-9])(\.|$)",RegexOptions.IgnoreCase)) return false;
        }
        return true;
    }
    internal static UpdateIndex Parse(byte[] data) {
        int split=Array.IndexOf(data,(byte)10);
        if (split<128 || split>1024 || data.Length>8388608)
            throw new InvalidDataException("Invalid update index.");
        byte[] signed = new byte[data.Length-split-1];
        Array.Copy(data,split+1,signed,0,signed.Length);
        using(var key = new RSACryptoServiceProvider(new CspParameters(24) {Flags=CspProviderFlags.CreateEphemeralKey}))
        using(var reader = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("update-key"))) {
            key.FromXmlString(reader.ReadToEnd());
            if(!key.VerifyData(signed,CryptoConfig.MapNameToOID("SHA256"),Convert.FromBase64String(Encoding.ASCII.GetString(data,0,split))))
                throw new InvalidDataException("Update signature verification failed.");
        }
        var lines=new UTF8Encoding(false,true).GetString(signed).Split('\n');
        var head=lines[0].Split('\t');
        if (head.Length!=4 || head[0]!="SPUPDATE1" || !Regex.IsMatch(head[1],@"^\d+\.\d+\.\d+$") ||
            !Regex.IsMatch(head[3],@"^[A-F0-9]{64}$") || lines.Length>40000)
            throw new InvalidDataException("Unrecognized update index.");
        var plan = new UpdateIndex { Version=head[1], Signed=data, ArchiveSize=Number(head[2]), ArchiveHash=head[3] };
        if(plan.ArchiveSize<1 || plan.ArchiveSize>2147483648L) throw new InvalidDataException("Unexpected archive size.");
        for (int i=1;i<lines.Length;i++) {
            if (lines[i]=="" && i==lines.Length-1) break;
            string[] row=lines[i].Split('\t');
            if(row.Length!=6 || !Regex.IsMatch(row[0],@"^[A-F0-9]{64}$") || (row[4]!="8" && row[4]!="0") ||
                !ValidName(row[5])) throw new InvalidDataException("Invalid update entry.");
            var e=new Entry { Name=row[5], Hash=row[0], Size=Number(row[1]), Packed=Number(row[2]),
                              Offset=Number(row[3]), Deflated=row[4]=="8" };
            if(e.Packed>plan.ArchiveSize || e.Offset<30 || e.Offset>plan.ArchiveSize-e.Packed ||
                e.Size>2147483648L || (!e.Deflated && e.Size!=e.Packed) ||
                (plan.Total+=e.Size)>8589934592L) throw new InvalidDataException("Invalid update range.");
            plan.Files.Add(e);
            plan.Lookup.Add(e.Name,e);
        }
        foreach (string path in new[]{"Play.exe","Play Cash Run.cmd","Intruder Maps/maps.json","Cash Run/mod/register.gd"})
            if(!plan.Lookup.ContainsKey(path)) throw new InvalidDataException("The update is incomplete.");
        plan.Files.Sort(delegate(Entry a,Entry b){return a.Offset.CompareTo(b.Offset);});
        long end=0;
        foreach(var e in plan.Files) {
            if(e.Offset<end) throw new InvalidDataException("Overlapping update ranges.");
            end=e.Offset+e.Packed;
        }
        return plan;
    }
}

internal sealed class PackUpdate {
    internal static string Managed, Location, Previous, Settings;
    internal static bool Online, IsSetup, Portable, CurrentOnly;
    internal static string KnownVersion;
    internal static bool Always {
        get { try { return File.ReadAllText(Settings).Trim()=="always"; } catch { return false; } }
        set {
            string dir=Path.GetDirectoryName(Settings);
            Package.CheckDestination(dir);
            Directory.CreateDirectory(dir);
            ReplaceText(Settings,Encoding.ASCII.GetBytes(value ? "always" : "ask"));
        }
    }
    static void ReplaceText(string path,byte[] data) {
        string tmp=Path.Combine(Path.GetDirectoryName(path),Path.GetRandomFileName());
        using (var f=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)) f.Write(data,0,data.Length);
        try {
            if(File.Exists(path)){Package.Regular(path);File.Replace(tmp,path,null);}
            else File.Move(tmp,path);
        } finally {if(File.Exists(tmp)) File.Delete(tmp);}
    }
    internal static bool IsPack(string folder) {
        return !String.IsNullOrEmpty(folder) && File.Exists(Path.Combine(folder,"Play.exe")) &&
            File.Exists(Path.Combine(folder,"Intruder Maps/maps.json")) && File.Exists(Path.Combine(folder,"Play Cash Run.cmd"));
    }
    internal static string InstalledVersion(string path) {
        if(!IsPack(path)) return null;
        try {
            string v=FileVersionInfo.GetVersionInfo(Path.Combine(path,"Play.exe")).FileVersion;
            return new Version(v).ToString(3);
        } catch {return null;}
    }
    internal static void Configure(string local,string home,bool setup,string reuse) {
        IsSetup=setup;
        Online=!setup && (!Path.GetFileName(Application.ExecutablePath).Equals("Play.exe",StringComparison.OrdinalIgnoreCase) ||
            (!File.Exists(Path.Combine(home,"Play Cash Run.cmd")) && !File.Exists(Path.Combine(home,"Intruder Maps/maps.json"))));
        Managed=Path.Combine(local,"Standard Procedures Mods",Package.Title);
        Settings=Path.Combine(Managed,"update-mode.txt");
        Package.Root=(Online || setup) ? Path.Combine(Managed,Package.Version) : home;
        var parent=Directory.GetParent(Package.Root);
        Portable=parent!=null && !String.Equals(parent.FullName,Managed,StringComparison.OrdinalIgnoreCase);
        Location=Portable ? (parent.Name=="Updates" && Path.GetFileName(Package.Root)==Package.Version ?
                 parent.FullName : Path.Combine(Package.Root,"Updates")) : Managed;
        Previous=IsPack(Package.Root)?Package.Root:null;
        if((Online || setup) && Previous==null && Directory.Exists(Managed)) {
            var best=new Version(0,0);
            foreach(string path in Directory.GetDirectories(Managed)) {
                Version v;
                if(Version.TryParse(Path.GetFileName(path),out v) && v>best && IsPack(path)) {
                    best=v; Previous=path;
                }
            }
        }
        if(Online && !IsPack(Package.Root) && IsPack(home)) Previous=home;
        if(!String.IsNullOrEmpty(reuse)) SelectPrevious(reuse);
        // A full setup install can also be opened from the small launcher offline.
        if(Online && IsPack(Package.Root) && String.IsNullOrEmpty(reuse)) {
            string hash;
            using(var sha=SHA256.Create())
            using(var file=File.OpenRead(Application.ExecutablePath))
                hash=BitConverter.ToString(sha.ComputeHash(file)).Replace("-","");
            if(Package.Valid(Path.Combine(Package.Root,"Play.exe"),hash)) Online=false;
        }
        KnownVersion=Online ? InstalledVersion(Previous) : Package.Version;
    }
    internal static void SelectPrevious(string path) {
        if(!IsPack(path)) throw new IOException("Choose the mod folder containing Play.exe, Play Cash Run.cmd and Intruder Maps.");
        Previous=Path.GetFullPath(path);
        KnownVersion=InstalledVersion(Previous);
    }
    // A previous installation is never overwritten. Its launcher follows a
    // signed activation record only after the new game's own setup succeeded.
    internal static bool Forward() {
        if (IsSetup) return false;
        try {
            string file=Path.Combine(Location,"Active.update");
            if(!File.Exists(file) || new FileInfo(file).Length>8388608) return false;
            var index=UpdateIndex.Parse(File.ReadAllBytes(file));
            var v=new Version(index.Version);
            if(v<new Version(Package.Version) || (!Online && v==new Version(Package.Version))) return false;
            string target=Path.Combine(Location,index.Version);
            string exe=Path.Combine(target,"Play.exe");
            if(!IsPack(target) || !Package.Valid(exe,index.Lookup["Play.exe"].Hash)) return false;
            if(!String.IsNullOrEmpty(Package.Source)) Package.CheckDestination(target);
            return RunLauncher(exe);
        } catch { return false; }
    }
    static string GameArg() {
        return String.IsNullOrWhiteSpace(Package.Source) ? "" : " --game-dir \""+Path.GetFullPath(Package.Source).TrimEnd('\\')+"\"";
    }
    static bool RunLauncher(string exe) {
        string args=GameArg();
        if(Package.Test) args+=" --test-root \""+Package.TestRoot.TrimEnd('\\')+"\"";
        using(var p=Process.Start(new ProcessStartInfo(exe,args){WorkingDirectory=Path.GetDirectoryName(exe),UseShellExecute=false}))
            return p!=null;
    }

    internal UpdateFeed Feed;
    internal UpdateIndex Index;
    internal string Destination;
    internal long Bytes, ReusedBytes;
    internal int Reused;
    internal bool Whole;
    internal static string FormatBytes(long n) {
        if (n>=1073741824L) return (n/1073741824.0).ToString("0.00")+" GiB";
        if (n>=1048576L) return (n/1048576.0).ToString("0.0")+" MiB";
        return ((n+1023)/1024)+" KiB";
    }
    sealed class Block {
        internal long Start, End;
        internal List<UpdateIndex.Entry> Entries=new List<UpdateIndex.Entry>();
    }
    readonly List<Block> chunks=new List<Block>();
    internal static PackUpdate Check(Action<string> status) {
        status("Checking GitHub for updates...");
        var feed=UpdateFeed.Latest();
        Version latest=new Version(feed.Version);
        if(latest<new Version(Package.Version)) {
            if (Online) throw new IOException("The launcher is newer than the public release.");
            return null;
        }
        if(!Online && latest<=new Version(Package.Version)) return null;
        if(Online && KnownVersion!=null && latest<new Version(KnownVersion))
            throw new IOException("A newer version is already installed.");
        status("Checking the signed file list...");
        var index=UpdateIndex.Parse(feed.ReadIndex());
        if(index.Version!=feed.Version || index.ArchiveSize!=feed.ArchiveBytes ||
           (feed.ArchiveHash!=null && index.ArchiveHash!=feed.ArchiveHash))
            throw new IOException("Release files do not match the signed update.");
        var plan=new PackUpdate { Feed=feed, Index=index, Destination=Path.Combine(Location,index.Version) };
        plan.Compare(status);
        return plan;
    }
    internal void Compare(Action<string> status) {
        Reused=0; ReusedBytes=0; Bytes=0; Whole=false; chunks.Clear();
        bool exists=Directory.Exists(Destination);
        string from=exists?Destination:Previous;
        if(!String.IsNullOrEmpty(from)) {
            status("Looking for files that can be reused...");
            Package.Regular(from);
        }
        // An older full installer already has most of the next release inside it.
        var bundled=IsSetup && !exists ? Package.Manifest() : null;
        Block current=null;
        foreach(var e in Index.Files) {
            e.Reuse=null; e.InflateScene=false; e.Embedded=false;
            if(!String.IsNullOrEmpty(from)) {
                var path=Package.PayloadPath(from,e.Name);
                if(File.Exists(path) && new FileInfo(path).Length==e.Size && Package.Valid(path,e.Hash)) {
                    e.Reuse=path; Reused++; ReusedBytes+=e.Size; continue;
                }
                // Source downloads may only contain the recovery archives.
                string archive=Package.SceneArchive(e.Name);
                UpdateIndex.Entry gz;
                if(!exists && archive!=null && Index.Lookup.TryGetValue(archive,out gz)) {
                    var compressed=Package.PayloadPath(from,archive);
                    if(Package.Valid(compressed,gz.Hash)) {
                        e.Reuse=compressed; e.InflateScene=true; Reused++; ReusedBytes+=e.Size; continue;
                    }
                }
            }
            string hash;
            if(bundled!=null && bundled.TryGetValue(e.Name,out hash) && hash==e.Hash) {
                e.Embedded=true; Reused++; ReusedBytes+=e.Size; continue;
            }
            if(exists) throw new IOException("An incomplete copy already exists in " + Destination +
                ". Move that folder aside, then run the launcher again.");
            // Group adjacent small changes to avoid a round trip per file.
            // Cap the gaps so that an unchanged map is never downloaded as padding.
            if(current==null || e.Offset-current.End>4096 || e.Offset+e.Packed-current.Start>16777216) {
                current=new Block { Start=e.Offset };
                chunks.Add(current);
            }
            current.End=e.Offset+e.Packed;
            current.Entries.Add(e);
        }
        Whole=Reused==0;
        if(Whole) Bytes=Index.ArchiveSize;
        else foreach(var b in chunks) Bytes+=b.End-b.Start;
    }

    static void CopyFile(Stream source,string stage,UpdateIndex.Entry e) {
        string target=Path.Combine(stage,e.Name);
        Directory.CreateDirectory(Path.GetDirectoryName(target));
        byte[] buffer=new byte[81920];
        using(var output=new FileStream(target,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
            long left=e.Size;
            while(left>0) {
                int n=source.Read(buffer,0,(int)Math.Min(left,buffer.Length));
                if(n<=0) throw new EndOfStreamException("Short download for "+e.Name);
                output.Write(buffer,0,n);left-=n;
            }
        }
        if(!Package.Valid(target,e.Hash)) throw new InvalidDataException("File verification failed for "+e.Name);
    }

    void Materialize(string stage, Action<string> status) {
        long sent=0;
        var interval=Stopwatch.StartNew();
        Action<long> progress=delegate(long delta){
            sent+=delta;
            if(interval.ElapsedMilliseconds>110 || sent==Bytes) {
                status("Downloading "+FormatBytes(sent)+" of "+FormatBytes(Bytes)+"   ("+(sent*100/Bytes)+"%)");
                interval.Restart();
            }
        };
        string transfer=Path.Combine(stage,".transfer");
        if(Whole) {
            status("Downloading the first installation...");
            using(var output=new FileStream(transfer,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                Feed.CopyFull(output,progress);
            status("Verifying the downloaded ZIP...");
            if (!Package.Valid(transfer,Index.ArchiveHash)) throw new InvalidDataException("Downloaded ZIP failed verification.");
            using(var zip=ZipFile.OpenRead(transfer)) {
                if(zip.Entries.Count!=Index.Files.Count) throw new InvalidDataException("Wrong number of files.");
                status("Unpacking and checking the maps...");
                foreach(var e in Index.Files) {
                    var item=zip.GetEntry(Package.Title+"/"+e.Name);
                    if(item==null || item.Length!=e.Size) throw new InvalidDataException("Incomplete download for "+e.Name);
                    using(var input=item.Open()) CopyFile(input,stage,e);
                }
            }
            File.Delete(transfer);
        } else {
            status("Reusing "+Reused.ToString("N0")+" local files...");
            foreach(var e in Index.Files) if(e.Reuse!=null) {
                using(var input=File.OpenRead(e.Reuse)) {
                    if(e.InflateScene) {
                        using(var gzip=new GZipStream(input,CompressionMode.Decompress)) CopyFile(gzip,stage,e);
                    } else CopyFile(input,stage,e);
                }
            }
            if(IsSetup) {
                using(var zip=new ZipArchive(Package.Resource("bundle"),ZipArchiveMode.Read)) {
                    foreach(var e in Index.Files) if(e.Embedded) {
                        var item=zip.GetEntry(Package.Title+"/"+e.Name);
                        if(item==null || item.Length!=e.Size) throw new InvalidDataException("Incomplete setup bundle.");
                        using(var input=item.Open()) CopyFile(input,stage,e);
                    }
                }
            }
            status("Downloading changed files...");
            foreach(var block in chunks) {
                using(var output=new FileStream(transfer,FileMode.CreateNew,FileAccess.Write,FileShare.None))
                    Feed.CopyRange(block.Start,block.End-block.Start,output,progress);
                using(var file=File.OpenRead(transfer)) {
                    foreach(var e in block.Entries) {
                        file.Position=e.Offset-block.Start;
                        if(e.Deflated) {
                            using(var stream=new DeflateStream(file,CompressionMode.Decompress,true)) CopyFile(stream,stage,e);
                        } else CopyFile(file,stage,e);
                    }
                }
                File.Delete(transfer);
            }
        }
        if(sent!=Bytes) throw new IOException("The GitHub download was incomplete.");
    }

    internal void Apply(bool shortcut, Action<string> status) {
        if(!File.Exists(Path.Combine(Package.Source,Package.GameExe))) throw new IOException("Locate Standard Procedures in Steam first.");
        Package.CheckDestination(Destination);
        Directory.CreateDirectory(Location);
        Package.Regular(Location);
        using (var gate = new FileStream(Path.Combine(Location,".install-lock"),FileMode.OpenOrCreate,
                                         FileAccess.ReadWrite,FileShare.None,4096,FileOptions.DeleteOnClose)) {
            bool fresh=!Directory.Exists(Destination);
            string stage=Path.Combine(Location,".download-"+Guid.NewGuid().ToString("N"));
            bool created=false;
            if(fresh) {
                var drive=new DriveInfo(Path.GetPathRoot(Location));
                if(drive.AvailableFreeSpace < Index.Total + 512L*1048576 + (Whole?Index.ArchiveSize:0))
                    throw new IOException("Not enough free space. Keep room for a separate copy and temporary download.");
                if(Directory.Exists(stage)) throw new IOException("Unexpected staging directory.");
                Directory.CreateDirectory(stage);
                try {
                    Package.Regular(stage);
                    Materialize(stage,status);
                    Directory.Move(stage,Destination);
                    created=true;
                } finally {if(Directory.Exists(stage)) Directory.Delete(stage,true);}
            }
            try {
                Package.CheckDestination(Destination);
                string exe=Path.Combine(Destination,"Play.exe");
                if(!Package.Valid(exe,Index.Lookup["Play.exe"].Hash)) throw new InvalidDataException("The new Play.exe could not be verified.");
                status("Preparing the new game copy...");
                var info=new ProcessStartInfo(exe,"--prepare-only"+GameArg()) {
                    UseShellExecute=false,CreateNoWindow=true,WorkingDirectory=Destination,RedirectStandardError=true
                };
                using(var proc=Process.Start(info)) {
                    if(proc==null) throw new IOException("Could not start the new launcher.");
                    string error=proc.StandardError.ReadToEnd();
                    proc.WaitForExit();
                    if(proc.ExitCode!=0) throw new IOException("Update preparation failed. "+error.Trim());
                }
                if(shortcut && !Portable) Package.Shortcut(Destination,Index.Version);
                ReplaceText(Path.Combine(Location,"Active.update"),Index.Signed);
            } catch {
                // Only take our own fresh directory out of service. Never alter
                // a preexisting installation or the previous activation record.
                if(created && Directory.Exists(Destination)) {
                    Package.Regular(Destination);
                    Directory.Move(Destination,stage);
                    Directory.Delete(stage,true);
                }
                throw;
            }
        }
        Package.Root=Destination;
        Package.ActiveVersion=Index.Version;
        Package.Result=0;Package.Ready=true;
        status("Ready to play  "+Index.Version+".");
    }
}
