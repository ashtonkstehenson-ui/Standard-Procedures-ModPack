using System;
using System.ComponentModel;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

internal sealed class Window : ThemeForm {
    static readonly Color Ink=Color.FromArgb(218,227,234), Muted=Color.FromArgb(155,172,188),
        Gold=Color.FromArgb(225,177,108), Green=Color.FromArgb(114,192,162),
        PanelColor=Color.FromArgb(29,40,53), Accent=Color.FromArgb(33,98,97),
        Paper=Color.FromArgb(18,24,33), White=Color.FromArgb(207,219,227),
        Tile=Color.FromArgb(47,62,78);
    readonly TextBox path=new TextBox();
    readonly CheckBox always=new CheckBox(), shortcut=new CheckBox();
    readonly Label state,note,status,detected,version,caption;
    readonly ActionButton browse,check,main,other,files;
    readonly ProgressBar busy=new ProgressBar();
    PackUpdate plan;
    bool working,scanning;
    const int X=367, W=483;
    static Font Face(float px, bool mono=false, bool bold=true) {
        return new Font(mono?"Consolas":"Segoe UI",px,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
    }
    Label TextAt(string s,int x,int y,int w,int h,Font font,Color color,Color background,ContentAlignment align=ContentAlignment.MiddleLeft) {
        var c=new Label { Text=s, UseMnemonic=false, Font=font,ForeColor=color,BackColor=background,
            Bounds=new Rectangle(x,y,w,h),TextAlign=align, AutoEllipsis=true, Padding=Padding.Empty };
        Add(c);
        return c;
    }
    ActionButton ButtonAt(string name,int x,int y,int w,int h,Color bg,Color fg,int size=14) {
        var c=new ActionButton {Text=name,BackColor=bg,ForeColor=fg,Bounds=new Rectangle(x,y,w,h),
            Font=Face(size,true),UseMnemonic=false};
        c.FlatAppearance.BorderSize=0;
        Add(c);
        return c;
    }
    void Box(CheckBox c,string label,int top,bool value) {
        c.Text=label;c.BackColor=Paper;c.ForeColor=Ink;c.Font=Face(15,false,false);
        c.Bounds=new Rectangle(X+2,top,W-4,28);c.Checked=value;
        Add(c);
    }
    readonly Panel playPage=new Panel(), settings=new Panel();
    readonly ActionButton playTab, settingsTab, back;
    readonly Label description;
    Control layer;
    void Add(Control c) {
        if(layer==null) Controls.Add(c);
        else { c.Left-=layer.Left; c.Top-=layer.Top; layer.Controls.Add(c); }
    }
    bool SteamReady() {
        return !String.IsNullOrWhiteSpace(Package.Source) && File.Exists(Path.Combine(Package.Source,Package.GameExe));
    }
    void Tab(bool prefs) {
        settings.Visible=prefs;
        playPage.Visible=!prefs;
        playTab.BackColor=prefs?Paper:PanelColor;
        playTab.ForeColor=prefs?Muted:Gold;
        settingsTab.BackColor=prefs?PanelColor:Paper;
        settingsTab.ForeColor=prefs?Gold:Muted;
        RefreshActions();
    }
    internal Window(bool addShortcut) {
        SuspendLayout();
        Text="Standard Procedures   /   Cash Run Map Pack";
        ShowIcon=false;
        FormBorderStyle=FormBorderStyle.FixedSingle;
        ClientSize=new Size(880,540);
        StartPosition=FormStartPosition.CenterScreen;
        MaximizeBox=false;
        Font=Face(15,false,false);
        playTab=ButtonAt("PLAY",X+2,24,106,38,PanelColor,Gold,16);
        settingsTab=ButtonAt("SETTINGS",X+114,24,131,38,Paper,Muted,16);
        playTab.Click+=delegate {Tab(false);};
        settingsTab.Click+=delegate {Tab(true);};
        version=TextAt("v"+Package.Version,753,29,97,27,Face(15,true),Muted,PanelColor,ContentAlignment.MiddleCenter);
        TextAt("",X+2,64,W-2,2,Font,Tile,Tile);
        foreach(Panel page in new[]{playPage,settings}) {
            page.Bounds=new Rectangle(337,75,543,465);
            page.BackColor=Paper;Controls.Add(page);
        }
        layer=playPage;
        TextAt("Cash Run Map Pack",X-2,82,W+2,53,Face(34),Ink,Paper);
        caption=TextAt("",X,134,W,26,Face(15,false,false),Muted,Paper);
        playPage.Paint+=delegate(object obj,PaintEventArgs e) {
            using(var bg=new SolidBrush(PanelColor))
                e.Graphics.FillRectangle(bg,X+2-playPage.Left,181-playPage.Top,W-2,108);
        };
        state=TextAt("UPDATES",385,197,330,28,Face(18,true),Gold,PanelColor);
        note=TextAt("Checking GitHub...",385,231,449,45,Face(15,false,false),White,PanelColor);
        check=ButtonAt("CHECK NOW",727,196,106,32,Tile,Ink,13);
        check.Click+=delegate{Scan(false);};
        description=TextAt("",X,309,304,56,Face(15,false,false),Ink,Paper);
        other=ButtonAt("FIND MY PACK",680,313,170,46,Tile,White);
        other.Click+=delegate {
            if(!SteamReady()) {Tab(true);SelectGame();return;}
            if(PackUpdate.Online && !Package.Ready) {
                using(var dlg=new OpenFileDialog {Title="Select Play.exe inside the existing mod pack",Filter="Mod pack launcher|Play.exe"}) {
                    if(dlg.ShowDialog(this)!=DialogResult.OK)return;
                    try {PackUpdate.SelectPrevious(Path.GetDirectoryName(dlg.FileName)); Scan(false);}
                    catch(Exception ex){MessageBox.Show(this,ex.Message,Text);}
                }
            } else Run(false);
        };
        busy.Bounds=new Rectangle(X+2,381,W-2,6);busy.Style=ProgressBarStyle.Marquee;busy.Visible=false;Add(busy);
        status=TextAt("Leave Steam running and close the game before setup.",X,391,W,43,Face(14,false,false),Muted,Paper);
        main=ButtonAt("PLAY",X+2,447,W-2,62,Accent,Ink,22);
        main.Click+=delegate {
            if(Package.Ready) {Play();return;}
            if(!SteamReady()) {Tab(true);SelectGame();return;}
            if(plan!=null && plan.Bytes>0) {
                string prompt="Download "+PackUpdate.FormatBytes(plan.Bytes)+" for version "+plan.Index.Version+" from GitHub?\n\n"+
                    (plan.Reused==0?"This is the full pack.":"The launcher will reuse "+plan.Reused.ToString("N0")+" existing files.")+
                    "\n\nInstall in "+plan.Destination;
                if(MessageBox.Show(this,prompt,"Confirm download",MessageBoxButtons.YesNo,
                    MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
            }
            Run(plan!=null);
        };
        layer=settings;
        TextAt("Launcher settings",X-2,82,W+2,53,Face(33),Ink,Paper);
        TextAt("STEAM GAME FOLDER",X,153,251,24,Face(15,true),Ink,Paper);
        detected=TextAt("",X+254,153,229,24,Face(14,true),Green,Paper,ContentAlignment.MiddleRight);
        var border=new Panel {Bounds=new Rectangle(X+2,185,W-116,40),BackColor=PanelColor};
        border.Paint+=delegate(object s,PaintEventArgs e){ControlPaint.DrawBorder(e.Graphics,border.ClientRectangle,Muted,ButtonBorderStyle.Solid);};
        path.BorderStyle=BorderStyle.None;path.Font=Face(14,false,false);path.ForeColor=Ink;path.BackColor=PanelColor;
        path.Bounds=new Rectangle(9,10,border.Width-18,24);path.Text=Package.Source;path.AccessibleName="Steam game folder";
        border.Controls.Add(path);Add(border);
        browse=ButtonAt("BROWSE",748,185,102,40,Tile,White);
        browse.Click+=delegate{SelectGame();};
        path.TextChanged+=delegate{Detect();RefreshActions();};
        TextAt("UPDATES",X,249,W,23,Face(15,true),Ink,Paper);
        Box(always,"Always update when the launcher opens",277,PackUpdate.Always);
        TextAt("Leave this off to review the download size and confirm each update.",X,306,W,43,Face(14,false,false),Muted,Paper);
        bool reverting=false;
        always.CheckedChanged+=delegate{
            if(reverting)return;
            try {PackUpdate.Always=always.Checked;}
            catch(Exception ex) {
                reverting=true;
                always.Checked=PackUpdate.Always;
                reverting=false;
                MessageBox.Show(this,ex.Message,"Could not save update preference");
            }
        };
        Box(shortcut,"Create a desktop shortcut after installation",361,addShortcut);
        shortcut.Visible=(PackUpdate.IsSetup || PackUpdate.Online);
        files=ButtonAt("FILE LOCATIONS",X+2,451,200,54,Tile,White,15);
        files.Click+=delegate {using(var f=new FileLocations((PackUpdate.IsSetup || PackUpdate.Online) && shortcut.Checked))f.ShowDialog(this);};
        back=ButtonAt("BACK TO PLAY",582,451,268,54,Accent,Ink,17);
        back.Click+=delegate{Tab(false);};
        FormClosing+=delegate(object s,FormClosingEventArgs e) {
            if(working && e.CloseReason==CloseReason.UserClosing)e.Cancel=true;
        };
        Shown+=delegate{Scan(true);};
        Detect(); Tab(false);
        ResumeLayout();
    }
    void SelectGame() {
        using(var dlg=new OpenFileDialog {Title="Locate Standard Procedures in Steam",Filter="Standard Procedures|Standard_Procedures.exe"}) {
            if(Directory.Exists(path.Text))dlg.InitialDirectory=path.Text;
            if(dlg.ShowDialog(this)==DialogResult.OK) {path.Text=Path.GetDirectoryName(dlg.FileName);Tab(false);}
        }
    }
    void Detect() {
        Package.Source=path.Text.Trim().Trim('"');
        bool ok=SteamReady();
        detected.Text=ok?"GAME FOUND":"SELECT GAME";
        detected.ForeColor=ok?Green:Color.LightSalmon;
    }
    void RefreshActions() {
        bool online=PackUpdate.Online;
        bool offer=plan!=null && !Package.Ready;
        bool found=SteamReady();
        string installed=Package.Ready?Package.ActiveVersion:PackUpdate.InstalledVersion(PackUpdate.Previous);
        caption.Text=(installed==null?"First installation":"Installed  "+installed)+"   /   "+(found?"Steam game found":"Locate the Steam game in Settings");
        main.Text=Package.Ready?"PLAY":!found?"LOCATE GAME":offer?(plan.Reused>0?"UPDATE":"INSTALL"):
            online?"INSTALL":PackUpdate.IsSetup?"INSTALL":"PLAY";
        if(offer && plan.Reused==plan.Index.Files.Count && found)main.Text="VERIFY";
        if(working)main.Text="PLEASE WAIT";
        main.Enabled=!working && (!found || !online || Package.Ready || offer);
        browse.Enabled=path.Enabled=!working && !Package.Ready;
        shortcut.Enabled=!working && !Package.Ready;
        always.Enabled=files.Enabled=settingsTab.Enabled=!working;
        check.Enabled=!scanning && !working && !Package.Ready;
        other.Visible=!Package.Ready && found && (online || offer);
        other.Text=online?"FIND MY PACK":PackUpdate.IsSetup?"USE BUNDLED":"PLAY CURRENT";
        other.Enabled=!working && !scanning;
        description.Width=other.Visible?296:W;
        description.Text=Package.Ready?"Host a match or join a friend through Steam.":
            !found?"Choose the folder containing Standard_Procedures.exe.":
            online?"Already have a portable copy? Select its Play.exe to reuse files.":
            offer?"Update now or use your current version.":
            PackUpdate.IsSetup?"Includes all maps, weapons and outfits. Steam files stay unchanged.":
            "Cash Run, Bank Raid, Gun Game and Defusal.\nIncludes Field Kit and Double Stitch.";
        busy.Visible=working;
        AcceptButton=settings.Visible?back:(main.Enabled?main:null);
    }
    void Post(string value) {
        if(IsDisposed || !IsHandleCreated)return;
        try { BeginInvoke(new Action(delegate{status.Text=value;})); }catch(InvalidOperationException){}
    }
    void Scan(bool startup) {
        if(scanning || working || Package.Ready)return;
        scanning=true;plan=null;
        state.Text="CHECKING FOR UPDATES";
        note.Text="Contacting GitHub...";
        bool automatic=startup && !PackUpdate.CurrentOnly && always.Checked;
        RefreshActions();
        var worker=new BackgroundWorker();
        worker.DoWork+=delegate(object sender,DoWorkEventArgs e) {
            e.Result=PackUpdate.Check(delegate(string s) { if(!working)Post(s); });
        };
        worker.RunWorkerCompleted+=delegate(object sender,RunWorkerCompletedEventArgs e) {
            if(IsDisposed || Disposing)return;
            scanning=false;
            if(working || Package.Ready)return;
            if(e.Error!=null) {
                state.Text="UPDATE CHECK UNAVAILABLE";
                note.Text=e.Error.Message;
                status.Text=PackUpdate.Online?"Try again or open Play.exe in your installed folder.":"You can play offline with your local files.";
            } else if(e.Result==null) {
                state.Text="UP TO DATE";
                note.Text="Version "+Package.Version+"  /  GitHub stable release";
                status.Text=PackUpdate.IsSetup?"Allow 3 GiB for a separate installation.":"Start Steam, then choose Play.";
            } else {
                plan=(PackUpdate)e.Result;
                bool all=plan.Reused==plan.Index.Files.Count;
                state.Text=(all?"INSTALLED  ":plan.Reused>0?"UPDATE  ":"INSTALL  ")+"v"+plan.Index.Version;
                note.Text=all?"All files match the release. Verify to prepare the game.":
                    "Download "+PackUpdate.FormatBytes(plan.Bytes)+(plan.Reused==0?"  /  Full pack":
                    "  /  Reuse "+plan.Reused.ToString("N0")+" files"+(PackUpdate.KnownVersion!=null?" from "+PackUpdate.KnownVersion:""));
                status.Text=PackUpdate.Online && plan.Reused==0 ? "Allow 3 GiB plus space for the download. Steam files stay unchanged." :
                    "Your current installation stays in place.";
            }
            RefreshActions();
            if(automatic && always.Checked && plan!=null && plan.Reused>0 && plan.Bytes>0 && SteamReady()) {Tab(false);Run(true);}
        };
        worker.RunWorkerAsync();
    }
    void Run(bool update) {
        if(working || (PackUpdate.Online && !update))return;
        Detect();
        if(!File.Exists(Path.Combine(Package.Source,Package.GameExe))) {
            status.Text="Choose Browse and locate Standard_Procedures.exe in Steam.";return;
        }
        bool add=(PackUpdate.Online || PackUpdate.IsSetup) && shortcut.Checked;
        var selected=plan;
        bool launch=!update && !PackUpdate.IsSetup;
        working=true;RefreshActions();
        var worker=new BackgroundWorker();
        worker.DoWork+=delegate {
            if(update)selected.Apply(add,Post);else Package.Prepare(add,Post);
        };
        worker.RunWorkerCompleted+=delegate(object sender,RunWorkerCompletedEventArgs e) {
            working=false;
            if(e.Error!=null) {
                status.Text=update?"Update stopped. Your previous installation is unchanged.":"Check the message, then try again.";
                RefreshActions();
                MessageBox.Show(this,e.Error.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning);
                return;
            }
            string active=update?selected.Index.Version:Package.Version;
            version.Text="v"+active;
            state.Text="READY TO PLAY";
            note.Text="Version "+active+"  /  13 maps, Field Kit and Double Stitch";
            status.Text="Steam must be running. Press Play to start the game.";
            RefreshActions();
            Tab(false);main.Select();
            if(launch)Play();
        };
        worker.RunWorkerAsync();
    }
    void Play() {
        try { Package.Launch();Close(); }
        catch(Exception ex) { MessageBox.Show(this,ex.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning); }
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
            Line(box,"Offline installer   /   about 1.6 GiB",true);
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
        Text=Package.Title+" "+Package.ActiveVersion+"  /  File locations and removal";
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
