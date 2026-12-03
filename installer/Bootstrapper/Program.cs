using System.Diagnostics;
using System.Drawing.Drawing2D;
using System.Reflection;
using System.Runtime.InteropServices;
using Microsoft.Win32;

namespace LunoraRealms.Installer;

internal static class Program
{
    [STAThread] static void Main() { ApplicationConfiguration.Initialize(); Application.Run(new SetupForm()); }
}
internal sealed class SetupForm : Form
{
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
    const int WM_NCLBUTTONDOWN = 0xA1;
    readonly Color ink = Color.FromArgb(25,22,48), panel = Color.FromArgb(34,30,62), muted = Color.FromArgb(183,176,205);
    readonly TextBox folder = new(); readonly ComboBox lang = new(); readonly CheckBox desktop = new();
    readonly Button action = new(), browse = new(); readonly Label status = new(); readonly ProgressBar progress = new();
    bool done, busy;
    const string KeyName = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\{B1E2A2B0-2B2C-4D56-9F21-7D8B3A1E6C42}_is1";
    public SetupForm()
    {
        Text="Lunora Realms Setup"; ClientSize=new Size(900,570); FormBorderStyle=FormBorderStyle.None; StartPosition=FormStartPosition.CenterScreen; BackColor=ink; Font=new Font("Segoe UI",10);
        try { using var s=Assembly.GetExecutingAssembly().GetManifestResourceStream("LunoraRealms.Installer.AppIcon.ico"); if(s!=null) Icon=new Icon(s); } catch {}
        var hero=new Panel{Dock=DockStyle.Left,Width=330}; hero.Paint+=PaintHero;
        var body=new Panel{Dock=DockStyle.Fill,BackColor=panel}; Controls.Add(body); Controls.Add(hero);
        var bar=new Panel{Location=new Point(0,0),Size=new Size(570,38),BackColor=panel}; bar.MouseDown+=(_,e)=>{if(e.Button==MouseButtons.Left){ReleaseCapture();SendMessage(Handle,WM_NCLBUTTONDOWN,new IntPtr(2),IntPtr.Zero);}};
        var close=new Button{Text="×",Location=new Point(520,0),Size=new Size(45,36),FlatStyle=FlatStyle.Flat,ForeColor=muted,BackColor=panel,Font=new Font("Segoe UI",18)}; close.FlatAppearance.BorderSize=0; close.Click+=(_,_)=>Close(); bar.Controls.Add(close);
        var min=new Button{Text="−",Location=new Point(475,0),Size=new Size(42,36),FlatStyle=FlatStyle.Flat,ForeColor=muted,BackColor=panel,Font=new Font("Segoe UI",16)}; min.FlatAppearance.BorderSize=0; min.Click+=(_,_)=>WindowState=FormWindowState.Minimized; bar.Controls.Add(min); body.Controls.Add(bar);
        Add(body,"YOUR PERSONAL GAME UNIVERSE",9,muted,40,52,450,24,true);
        Add(body,"Твои миры начинаются здесь",23,Color.FromArgb(250,241,222),40,82,480,38,true);
        Add(body,"Установите Lunora Realms и соберите свою игровую историю в одном месте.",10,muted,42,128,475,42,false);
        Add(body,"Папка установки",9,Color.Gainsboro,42,194,300,22,true);
        folder.SetBounds(42,222,370,38); folder.Text=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Programs","Lunora Realms"); folder.BackColor=Color.FromArgb(48,43,78); folder.ForeColor=Color.White; folder.BorderStyle=BorderStyle.FixedSingle; body.Controls.Add(folder);
        browse.Text="Обзор"; browse.SetBounds(422,221,90,39); Style(browse,false); browse.Click+=(_,_)=>{using var d=new FolderBrowserDialog{SelectedPath=folder.Text};if(d.ShowDialog(this)==DialogResult.OK)folder.Text=d.SelectedPath;}; body.Controls.Add(browse);
        Add(body,"Язык установщика",9,Color.Gainsboro,42,284,250,22,true);
        lang.SetBounds(42,312,190,36); lang.DropDownStyle=ComboBoxStyle.DropDownList; lang.Items.AddRange(new object[]{"Русский","English"});lang.SelectedIndex=0;lang.BackColor=Color.FromArgb(48,43,78);lang.ForeColor=Color.White;body.Controls.Add(lang);
        desktop.Text="Создать ярлык на рабочем столе";desktop.Checked=true;desktop.SetBounds(42,372,300,28);desktop.ForeColor=Color.Gainsboro;desktop.BackColor=panel;body.Controls.Add(desktop);
        progress.SetBounds(42,425,470,8);progress.Visible=false;body.Controls.Add(progress);
        status.SetBounds(42,440,470,28);status.ForeColor=muted;status.Font=new Font("Segoe UI",8.5f);status.Text="Установка без лишних окон и сложных настроек.";body.Controls.Add(status);
        action.Text="УСТАНОВИТЬ REALMS";action.SetBounds(292,480,220,48);Style(action,true);action.Click+=async(_,_)=>{if(done)Launch();else await Install();};body.Controls.Add(action);
        Detect();
    }
    void Add(Control p,string t,float sz,Color c,int x,int y,int w,int h,bool bold){p.Controls.Add(new Label{Text=t,Font=new Font("Segoe UI",sz,bold?FontStyle.Bold:FontStyle.Regular),ForeColor=c,BackColor=Color.Transparent,Location=new Point(x,y),Size=new Size(w,h)});}
    void Style(Button b,bool primary){b.FlatStyle=FlatStyle.Flat;b.FlatAppearance.BorderSize=primary?0:1;b.FlatAppearance.BorderColor=Color.FromArgb(120,104,155);b.BackColor=primary?Color.FromArgb(196,161,112):Color.FromArgb(48,43,78);b.ForeColor=primary?ink:Color.White;b.Font=new Font("Segoe UI",9,FontStyle.Bold);b.Cursor=Cursors.Hand;}
    void Detect(){foreach(var hive in new[]{Registry.CurrentUser,Registry.LocalMachine})try{using var k=hive.OpenSubKey(KeyName);if(k==null)continue;var dir=k.GetValue("InstallLocation") as string;if(!string.IsNullOrWhiteSpace(dir)&&Directory.Exists(dir))folder.Text=dir;action.Text="ОБНОВИТЬ REALMS";status.Text="Найдена установленная версия. Обновим приложение поверх неё.";break;}catch{}}

    void PaintHero(object? sender,PaintEventArgs e)
    {
        var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;var r=((Control)sender!).ClientRectangle;
        using(var bg=new LinearGradientBrush(r,Color.FromArgb(57,39,88),Color.FromArgb(17,24,51),45))g.FillRectangle(bg,r);
        using(var glow=new SolidBrush(Color.FromArgb(24,227,198,158)))g.FillEllipse(glow,-75,110,430,430);
        using(var orbit=new Pen(Color.FromArgb(80,229,207,178),1.2f)){g.DrawEllipse(orbit,-42,150,390,390);g.DrawEllipse(orbit,-18,174,342,342);}
        var rnd=new Random(21);using var stars=new SolidBrush(Color.FromArgb(190,249,231,199));for(int i=0;i<70;i++){int x=rnd.Next(12,318),y=rnd.Next(12,550),s=i%9==0?3:1;g.FillEllipse(stars,x,y,s,s);}
        using(var moon=new SolidBrush(Color.FromArgb(255,246,226,193)))using(var cut=new SolidBrush(Color.FromArgb(255,38,30,67))){g.FillEllipse(moon,91,120,150,165);g.FillEllipse(cut,137,91,150,165);}
        using(var star=new SolidBrush(Color.FromArgb(255,255,239,204)))g.FillPolygon(star,Star(237,139,15,6));
        using var name=new Font("Segoe UI Semibold",25,FontStyle.Bold);using var small=new Font("Segoe UI",9);using var white=new SolidBrush(Color.FromArgb(250,244,230));using var soft=new SolidBrush(Color.FromArgb(210,214,202,220));var sf=new StringFormat{Alignment=StringAlignment.Center};
        g.DrawString("LUNORA",name,white,new RectangleF(0,320,330,42),sf);g.DrawString("REALMS",name,white,new RectangleF(0,358,330,42),sf);g.DrawString("YOUR PERSONAL GAME UNIVERSE",small,soft,new RectangleF(0,414,330,25),sf);
        using var line=new Pen(Color.FromArgb(130,220,190,151));g.DrawLine(line,95,449,235,449);
    }
    static PointF[] Star(float x,float y,float a,float b){var p=new PointF[10];for(int i=0;i<10;i++){double t=(-90+i*36)*Math.PI/180;float d=i%2==0?a:b;p[i]=new PointF(x+d*(float)Math.Cos(t),y+d*(float)Math.Sin(t));}return p;}
    async Task Install()
    {
        if(busy||string.IsNullOrWhiteSpace(folder.Text))return;busy=true;action.Enabled=browse.Enabled=folder.Enabled=lang.Enabled=desktop.Enabled=false;action.Text="УСТАНОВКА…";progress.Visible=true;progress.Style=ProgressBarStyle.Marquee;progress.MarqueeAnimationSpeed=24;status.Text="Подготавливаем игровую вселенную…";
        string temp=Path.Combine(Path.GetTempPath(),"Lunora-Realms-"+Guid.NewGuid().ToString("N")+".exe");
        try{
            await using(var input=Assembly.GetExecutingAssembly().GetManifestResourceStream("LunoraRealms.Installer.Lunora-Realms-Payload.exe")??throw new InvalidOperationException("Не найден пакет установки."))await using(var output=File.Create(temp))await input.CopyToAsync(output);
            string language=lang.SelectedIndex==0?"russian":"english";string args=$"/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LANG={language} /DIR=\"{folder.Text}\""+(desktop.Checked?" /TASKS=desktopicon":" /TASKS=");
            using var p=Process.Start(new ProcessStartInfo(temp,args){UseShellExecute=false,CreateNoWindow=true})??throw new InvalidOperationException("Не удалось запустить установщик.");await p.WaitForExitAsync();if(p.ExitCode!=0)throw new InvalidOperationException("Код завершения установщика: "+p.ExitCode);
            done=true;progress.Style=ProgressBarStyle.Continuous;progress.Value=100;status.Text="Lunora Realms установлена. Пора открывать новые миры.";action.Text="ЗАПУСТИТЬ REALMS";action.Enabled=true;
        }catch(Exception ex){status.Text="Не удалось завершить установку.";MessageBox.Show(this,ex.Message,"Lunora Realms",MessageBoxButtons.OK,MessageBoxIcon.Error);action.Text="ПОВТОРИТЬ";action.Enabled=true;busy=false;}
        finally{try{File.Delete(temp);}catch{}}
    }
    void Launch(){var app=Path.Combine(folder.Text,"lunora_realms.exe");if(File.Exists(app))Process.Start(new ProcessStartInfo(app){UseShellExecute=true});Close();}
}
