using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

internal class ThemeForm : Form {
    readonly Bitmap poster;
    [System.Runtime.InteropServices.DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr h,int key,ref int value,int size);
    protected override void OnHandleCreated(EventArgs e) {
        base.OnHandleCreated(e);
        if(Environment.OSVersion.Version.Major>=10) {
            int on=1;
            DwmSetWindowAttribute(Handle,20,ref on,4);
        }
    }
    internal ThemeForm() {
        DoubleBuffered=true;
        AutoScaleMode=AutoScaleMode.None;
        BackColor=Color.FromArgb(18,24,33);
        ClientSize=new Size(880,540);
        poster=HeistPoster.Render();
    }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.DrawImageUnscaled(poster,0,0);
        base.OnPaint(e);
    }
    protected override void Dispose(bool disposing) {
        if (disposing && poster!=null) poster.Dispose();
        base.Dispose(disposing);
    }
}

internal sealed class ActionButton : Button {
    bool over,down;
    internal ActionButton() {
        SetStyle(ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.ResizeRedraw | ControlStyles.AllPaintingInWmPaint,true);
        FlatStyle=FlatStyle.Flat;
        FlatAppearance.BorderSize=0;
        Cursor=Cursors.Hand;
        UseVisualStyleBackColor=false;
    }
    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); over=true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); over=false; Invalidate(); }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); down=e.Button==MouseButtons.Left; Invalidate(); }
    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); down=false; Invalidate(); }
    protected override void OnMouseCaptureChanged(EventArgs e) { base.OnMouseCaptureChanged(e); down=false; Invalidate(); }
    protected override void OnKeyDown(KeyEventArgs e) { base.OnKeyDown(e); if(e.KeyCode==Keys.Space) {down=true;Invalidate();} }
    protected override void OnKeyUp(KeyEventArgs e) { base.OnKeyUp(e); down=false; Invalidate(); }
    protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); down=false; Invalidate(); }
    protected override void OnPaint(PaintEventArgs e) {
        var g=e.Graphics;
        bool pressed=Enabled && down;
        Color color=!Enabled ? Color.FromArgb(38,47,58) :
                    pressed ? ControlPaint.Dark(BackColor,.12f) :
                    over ? Color.FromArgb(BackColor.R+Math.Min(13,255-BackColor.R),BackColor.G+Math.Min(13,255-BackColor.G),BackColor.B+Math.Min(13,255-BackColor.B)) : BackColor;
        Color ink=Enabled ? ForeColor : Color.FromArgb(143,156,168);
        g.Clear(color);
        int depth=pressed ? 1 : 3;
        using(var shade=new SolidBrush(Color.FromArgb(49,12,19,33)))
            g.FillRectangle(shade,0,Height-depth,Width,depth);
        if(FlatAppearance.BorderSize>0)
            ControlPaint.DrawBorder(g,ClientRectangle,
                FlatAppearance.BorderColor.IsEmpty?ink:FlatAppearance.BorderColor,ButtonBorderStyle.Solid);
        var bounds=new Rectangle(2,pressed?1:0,Math.Max(0,Width-4),Math.Max(0,Height-depth));
        var flags=TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                  TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.EndEllipsis;
        if(!UseMnemonic) flags|=TextFormatFlags.NoPrefix;
        else if(!ShowKeyboardCues) flags|=TextFormatFlags.HidePrefix;
        TextRenderer.DrawText(g,Text,Font,bounds,ink,flags);
        if(Focused && ShowFocusCues)
            ControlPaint.DrawFocusRectangle(g,Rectangle.Inflate(ClientRectangle,-4,-4),ink,color);
    }
}

internal static class HeistPoster {
    static void Artwork(Graphics g,string id,int x,int y,int h) {
        using (var data=System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream(id)) {
            if(data==null)return;
            using(var art=Image.FromStream(data)){
                int width=(int)Math.Round((double)art.Width*h/art.Height);
                g.DrawImage(art,new Rectangle(x-width/2,y,width,h));
            }
        }
    }
    static void Heading(Graphics g,string words,float y,float width,Color color) {
        using(var font=new Font("Impact",44,FontStyle.Regular,GraphicsUnit.Pixel))
        using(var brush=new SolidBrush(color)) {
            var box=g.MeasureString(words,font,500,StringFormat.GenericTypographic);
            var before=g.Save();
            g.TranslateTransform(24,y);
            g.ScaleTransform(width/box.Width,1f);
            g.DrawString(words,font,brush,0,0,StringFormat.GenericTypographic);
            g.Restore(before);
        }
    }
    internal static Bitmap Render() {
        var bmp=new Bitmap(337,540);
        using(var g=Graphics.FromImage(bmp)){
            g.Clear(Color.FromArgb(10,20,34));
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            Artwork(g,"heist",166,0,540);
            using (var shade=new SolidBrush(Color.FromArgb(35,6,14,22))) g.FillRectangle(shade,0,0,337,540);
            Heading(g,"STANDARD",16,213,Color.FromArgb(221,228,230));
            Heading(g,"PROCEDURES",59,263,Color.FromArgb(221,228,230));
            using(var line=new SolidBrush(Color.FromArgb(222,168,95)))
            using(var label=new Font("Consolas",14,FontStyle.Bold,GraphicsUnit.Pixel)) {
                g.FillRectangle(line,25,119,28,3);
                g.DrawString("M O D P A C K",label,line,59,111);
            }
            using (var fade=new LinearGradientBrush(new Rectangle(0,444,337,98),Color.Transparent,Color.FromArgb(205,5,11,16),90f))
                g.FillRectangle(fade,0,445,337,95);
            using (var shadow=new SolidBrush(Color.FromArgb(134,2,9,14)))
                g.FillEllipse(shadow,238,501,86,14);
            Artwork(g,"duck",285,281,236);
            using(var ink=new SolidBrush(Color.FromArgb(202,210,215)))
            using(var font=new Font("Consolas",13,FontStyle.Bold,GraphicsUnit.Pixel))
                g.DrawString("13 MAPS   /   4 MODES",font,ink,22,496);
        }
        return bmp;
    }
}
