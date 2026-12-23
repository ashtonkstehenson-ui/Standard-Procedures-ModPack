using System;
using System.ComponentModel;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

internal sealed class Window : Form {
    readonly TextBox path = new TextBox();
    readonly CheckBox shortcut = new CheckBox();
    readonly Button browse = new Button(), action = new Button();
    readonly Label status, caption;
    readonly ProgressBar progress = new ProgressBar();
    bool working;
    readonly Color amber = Color.FromArgb(255,201,86);
    readonly Color muted = Color.FromArgb(188,196,210);
    readonly Color ink = Color.FromArgb(20,24,31);

    Label TextAt(string value, float size, bool bold, Color color, int x, int y, int w, int h) {
        Label label = new Label {
            Text=value, ForeColor=color, UseMnemonic=false, AutoEllipsis=true,
            Font=new Font("Segoe UI",size,bold ? FontStyle.Bold : FontStyle.Regular),
            Bounds=new Rectangle(x,y,w,h)
        };
        Controls.Add(label);
        return label;
    }
    void AddButton(Button b,string label,Color back,Color fore,int x,int y,int w,int h) {
        b.Text=label;
        b.Font=new Font("Segoe UI",10,FontStyle.Bold);
        b.FlatStyle=FlatStyle.Flat;
        b.FlatAppearance.BorderSize=0;
        b.BackColor=back;
        b.ForeColor=fore;
        b.Bounds=new Rectangle(x,y,w,h);
        b.Cursor=Cursors.Hand;
        Controls.Add(b);
    }

#if SETUP
    readonly RichTextBox files = new RichTextBox();
    readonly Button details = new Button();
    void ShowFiles() {
        files.Clear();
        FileLocations.Fill(files,shortcut.Checked,false);
    }

#endif
    internal Window(bool addShortcut) {
        SuspendLayout();
        AutoScaleDimensions = new SizeF(96,96);
        AutoScaleMode = AutoScaleMode.Dpi;
        Text=Package.Title;
        FormBorderStyle=FormBorderStyle.FixedDialog;
        StartPosition=FormStartPosition.CenterScreen;
        MaximizeBox=false;
        ShowIcon=false;
        BackColor=ink;
        ForeColor=Color.White;
        #if SETUP
        ClientSize=new Size(606,577);
#else
        ClientSize=new Size(606,402);
#endif
        Font=new Font("Segoe UI",10);
        TextAt("STANDARD PROCEDURES     /     MODS  " + Package.Version,9,true,amber,28,22,540,22);
        TextAt(Package.Title,23,true,Color.White,25,46,560,49);
        caption=TextAt("Field Kit, Double Stitch, 13 maps and four modes. First setup runs a hidden wardrobe builder in a separate copy. Steam files stay unchanged.",10,false,muted,29,98,548,43);
        TextAt("STANDARD PROCEDURES FOLDER",9,true,muted,29,146,520,23);
        path.Bounds=new Rectangle(30,174,439,29);
        path.BackColor=Color.FromArgb(42,48,60);
        path.ForeColor=Color.White;
        path.BorderStyle=BorderStyle.FixedSingle;
        path.Text=Package.Source;
        Controls.Add(path);
        AddButton(browse,"Browse",Color.FromArgb(58,65,78),Color.White,478,171,98,32);
        browse.Click+=delegate {
            using (var dlg=new OpenFileDialog {
                Title="Select Standard_Procedures.exe in your Steam library",
                Filter="Standard Procedures|Standard_Procedures.exe", CheckFileExists=true
            }) {
                if (Directory.Exists(path.Text)) dlg.InitialDirectory=path.Text;
                if (dlg.ShowDialog(this)==DialogResult.OK) path.Text=Path.GetDirectoryName(dlg.FileName);
            }
        };
#if SETUP
        shortcut.Text="Create a desktop shortcut for " + Package.Version;
        shortcut.Bounds=new Rectangle(30,211,440,32);
        shortcut.Checked=addShortcut;
        shortcut.FlatStyle=FlatStyle.Standard;
        Controls.Add(shortcut);
        TextAt("FILE LOCATIONS    /    ALLOW 3 GiB + TEMP SPACE",9,true,amber,29,253,380,20);
        AddButton(details,"Details && removal",Color.FromArgb(50,58,71),Color.White,410,241,166,31);
        details.Click+=delegate { using (var window = new FileLocations(shortcut.Checked)) window.ShowDialog(this); };
        files.ReadOnly=true;
        files.BorderStyle=BorderStyle.None;
        files.BackColor=Color.FromArgb(32,38,49);
        files.DetectUrls=false;
        files.Bounds=new Rectangle(30,282,546,196);
        files.AccessibleName="File locations";
        files.TabStop=true;
        Controls.Add(files);
        shortcut.CheckedChanged+=delegate { ShowFiles(); };
        ShowFiles();
        string label="Install";
#else
        TextAt("Use CUSTOMIZE for outfits. Press B during a buying phase for Field Kit.",10,true,amber,29,231,546,53);
        string label="Play";
        Shown+=delegate { if (File.Exists(Path.Combine(path.Text,Package.GameExe))) Run(); };
#endif
        status=TextAt("Keep Steam open and close the game.",10,false,Color.White,29,333,386,58);
        progress.Bounds=new Rectangle(30,319,546,5);
        progress.Style=ProgressBarStyle.Marquee;
        progress.Visible=false;
        Controls.Add(progress);
        AddButton(action,label,amber,ink,427,334,149,42);
#if SETUP
        progress.Top+=175;
        status.Top+=175;
        action.Top+=175;
#endif
        action.Click+=delegate {Run();};
        AcceptButton=action;
        FormClosing+=delegate(object s,FormClosingEventArgs e) { if (working && e.CloseReason == CloseReason.UserClosing) e.Cancel=true; };
        ResumeLayout();
        action.Select();
    }
    void Play() {
        try { Package.Launch(); Close(); }
        catch (Exception ex) { MessageBox.Show(this,ex.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning); }
    }
    void Run() {
        if (working) return;
        if (Package.Ready) { Play(); return; }
        working=progress.Visible=true;
        path.Enabled=action.Enabled=browse.Enabled=shortcut.Enabled=false;
        Package.Source=path.Text.Trim().Trim('"');
        bool add=shortcut.Checked;
        var worker=new BackgroundWorker();
        worker.DoWork+=delegate {
            Package.Prepare(add,delegate(string s) {
                BeginInvoke(new Action(delegate {status.Text=s;}));
            });
        };
        worker.RunWorkerCompleted+=delegate(object sender, RunWorkerCompletedEventArgs e) {
            working=progress.Visible=false;
            action.Enabled=true;
            if (e.Error!=null) {
                path.Enabled=browse.Enabled=shortcut.Enabled=true;
                status.Text="Setup paused. Check the message and retry.";
                MessageBox.Show(this,e.Error.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning);
                return;
            }
            caption.Text="Choose CUSTOMIZE for Double Stitch, then HOST for a match. Press B during a buying phase to open Field Kit.";
            status.Text="Ready. Choose HOST to start a match.";
            action.Text="Play";
            action.Select();
#if !SETUP
            Play();
#endif
        };
        worker.RunWorkerAsync();
    }
}
internal sealed class FileLocations : Form {
    static readonly Color ink = Color.FromArgb(20,24,31);
    static readonly Color gold = Color.FromArgb(255,201,86);
    static readonly Color pearl = Color.FromArgb(226,231,241);
    static readonly Font heading = new Font("Segoe UI",9,FontStyle.Bold);
    static readonly Font body = new Font("Segoe UI",9);
    static void Line(RichTextBox box, string value, bool title) {
        box.Select(box.TextLength,0);
        box.SelectionIndent=8;
        box.SelectionRightIndent=8;
        box.SelectionFont=title ? heading : body;
        box.SelectionColor=title ? gold : pearl;
        box.AppendText(value + "\n");
    }
    internal static void Fill(RichTextBox box, bool shortcut, bool full) {
        Line(box,"Pack and launcher",true);
        Line(box,Package.Root,false);
        Line(box,"Private game copy   /   copied from Steam",true);
        Line(box,Package.GamePath,false);
        Line(box,"Outfits, settings, logs and shader cache for 1.13 Workshop",true);
        Line(box,Package.DataPath(Package.ProfileName),false);
        Line(box,"Setup helper settings",true);
        Line(box,Package.DataPath(Package.BuilderName),false);
        if (shortcut) {
            Line(box,"Desktop shortcut",true);
            Line(box,Package.ShortcutPath,false);
        } else {
            Line(box,"No new desktop shortcut",true);
        }
        if (full) {
            Line(box,"Temporary files during setup",true);
            Line(box,Path.Combine(Package.Root,"SPDoubleStitch","Stage-*"),false);
#if SETUP
            Line(box,Path.Combine(Path.GetDirectoryName(Package.Root),".staging-*"),false);
            Line(box,"Installer download   /   about 501 MiB",true);
            Line(box,Application.ExecutablePath,false);
#endif
            Line(box,"Keeping or removing the pack",true);
            Line(box,"The pack stays on disk after you quit. Allow 3 GiB plus room for the download and temporary files. Nothing needs to run in the background.",false);
            Line(box,"You can remove the downloaded installer or ZIP once setup succeeds. To uninstall, close the game and remove the pack folder and its shortcut. This also removes the private game copy. Steam files stay unchanged.",false);
            Line(box,"Keep both settings folders to preserve your data. This edition uses a separate 1.13 Workshop profile. Double Stitch also uses the setup helper folder.",false);
            Line(box,"Open File locations.cmd inside the pack to see this list again. Select any path and press Ctrl+C to copy it.",false);
        }
        box.Select(0,0);
        box.ScrollToCaret();
    }

    internal FileLocations(bool shortcut) {
        Text=Package.Title+" "+Package.Version+"  /  File locations and removal";
        AutoScaleDimensions=new SizeF(96,96);
        AutoScaleMode=AutoScaleMode.Dpi;
        StartPosition=FormStartPosition.CenterScreen;
        BackColor=ink;
        ShowIcon=false;
        ClientSize=new Size(700,560);
        MinimumSize=new Size(405,340);
        Padding=new Padding(14);
        var box = new RichTextBox {
            Dock=DockStyle.Fill, ReadOnly=true, DetectUrls=false, BorderStyle=BorderStyle.None,
            BackColor=ink, ForeColor=pearl, AccessibleName="File locations and removal"
        };
        Controls.Add(box);
        Fill(box,shortcut,true);
        KeyPreview=true;
        KeyDown+=delegate(object sender, KeyEventArgs e) { if (e.KeyCode==Keys.Escape) Close(); };
    }
}
