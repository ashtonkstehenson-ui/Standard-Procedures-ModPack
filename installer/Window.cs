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
        ClientSize=new Size(606,402);
        Font=new Font("Segoe UI",10);
        TextAt("STANDARD PROCEDURES     /     MODS  " + Package.Version,9,true,amber,28,22,540,22);
        TextAt(Package.Title,23,true,Color.White,25,46,560,49);
        caption=TextAt("Seven maps, four modes and Double Stitch clothing. First setup runs a hidden builder in a separate copy. Your Steam files stay unchanged.",10,false,muted,29,98,548,43);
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
        TextAt("Install folder",9,true,muted,29,253,510,19);
        TextAt(Package.Root,9,false,muted,29,274,546,45);
        string label="Install";
#else
        TextAt("Open CUSTOMIZE to change outfits, then HOST to pick a mode and map.",10,true,amber,29,231,546,53);
        string label="Play";
        Shown+=delegate { if (File.Exists(Path.Combine(path.Text,Package.GameExe))) Run(); };
#endif
        status=TextAt("Keep Steam open and close the game.",10,false,Color.White,29,333,386,58);
        progress.Bounds=new Rectangle(30,319,546,5);
        progress.Style=ProgressBarStyle.Marquee;
        progress.Visible=false;
        Controls.Add(progress);
        AddButton(action,label,amber,ink,427,334,149,42);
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
            caption.Text="Open CUSTOMIZE to try Double Stitch. Choose HOST for Defusal, Gun Game, Cash Run or Bank Raid.";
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
