// Larp by Ox • V11 • GPL-3.0-or-later
using System;
using System.Reflection;
using System.Diagnostics;
using System.IO;
using System.Drawing;
using System.Windows.Forms;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Linq;
[assembly: AssemblyTitle("Larp by Ox")]
[assembly: AssemblyProduct("Larp by Ox")]
[assembly: AssemblyDescription("Lanceur V11.2 pour LARP 0.6.3")]
[assembly: AssemblyCompany("Ox")]
[assembly: AssemblyVersion("11.2.0.0")]
[assembly: AssemblyFileVersion("11.2.0.0")]

namespace Ox {
internal static class Start {
    [STAThread] static void Main() {
        try {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (var gate = new Mutex(false,@"Local\LarpByOx-V11-UI")) {
                bool acquired = false;
                try { acquired=gate.WaitOne(0); } catch (AbandonedMutexException) { acquired=true; }
                if (!acquired) { MessageBox.Show("Le lanceur est déjà ouvert.","Larp by Ox");return; }
                try { using (var app = new Launcher()) Application.Run(app); }
                finally { gate.ReleaseMutex(); }
            }
        } catch (Exception ex) { MessageBox.Show(ex.Message, "Larp by Ox",MessageBoxButtons.OK,MessageBoxIcon.Error); }
    }
}
internal sealed class OxButton : Button {
    public readonly int Key;
    readonly Launcher app;
    bool hover;
    public OxButton(int id, Launcher form) {
        app=form; Key=id; AccessibleName=Skin.Names[id]; TabIndex=id+1; Cursor=Cursors.Hand;
        SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);
        FlatStyle=FlatStyle.Flat;FlatAppearance.BorderSize=0;UseVisualStyleBackColor=false;BackColor=Skin.Bg;
    }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(Skin.Bg);
        e.Graphics.ScaleTransform(Width/(float)Skin.Buttons[Key].Width,Height/(float)Skin.Buttons[Key].Height);
        Skin.Button(e.Graphics,Key,hover,Focused&&ShowFocusCues,Enabled,app.Mode,app.Compat,app.Busy,app.CheckedOption(Key));
    }
    protected override void OnMouseEnter(EventArgs e){hover=true;Invalidate();base.OnMouseEnter(e);}
    protected override void OnMouseLeave(EventArgs e){hover=false;Invalidate();base.OnMouseLeave(e);}
}
internal sealed class Launcher : Form {
    readonly string files=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Programme");
    readonly string home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Larp by Ox","V11");
    readonly OxButton[] actions = new OxButton[12];
    readonly TextBox path = new TextBox();
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    readonly ToolTip hint = new ToolTip();
    readonly float scale;
    readonly Bitmap hero;
    bool placeholder, error, reported, preparing;
    string status, currentLog, lastZip, lastError;
    long offset;
    int tick, progress, mode=2;
    bool compat=true, busy;
    readonly bool[] trials = {true,true,false};
    public bool CheckedOption(int id) {return id>=8 && id<=10 && trials[id-8];}
    DateTime began;
    public bool Busy { get { return busy; } }
    public bool Compat { get { return compat; } }
    public int Mode { get { return mode; } }
    int Px(int v) { return (int)Math.Round(v*scale); }
    Rectangle Area(Rectangle r) { return new Rectangle(Px(r.X),Px(r.Y),Px(r.Width),Px(r.Height)); }
    public Launcher() {
        Text="Larp by Ox   •   V11.2   •   Moteur Wave32";
        AutoScaleMode=AutoScaleMode.None; BackColor=Skin.Bg;
        MaximizeBox=false; FormBorderStyle=FormBorderStyle.FixedSingle;
        StartPosition=FormStartPosition.CenterScreen;
        DoubleBuffered=true;
        Icon=Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        var work=Screen.FromPoint(Cursor.Position).WorkingArea;
        using(var g=Graphics.FromHwnd(IntPtr.Zero))scale=Math.Min(g.DpiX/96f,Math.Min((work.Width-28f)/Skin.W,(work.Height-65f)/Skin.H));
        ClientSize=new Size(Px(Skin.W),Px(Skin.H));
        hero=new Bitmap(Px(Skin.W),Px(144));
        using(var g=Graphics.FromImage(hero)){ g.ScaleTransform(scale,scale);Skin.Quality(g);Skin.Banner(g); }
        Directory.CreateDirectory(home);
        string cfg=Path.Combine(home,"Choix-essai-11-2.txt");
        if(!File.Exists(cfg))cfg=Path.Combine(home,"Choix.txt");
        if(File.Exists(cfg)){
            var line=File.ReadAllLines(cfg);
            if(line.Length>=2){mode=line[0]=="3"?3:2;compat=line[1]!="0";}
        }
        var dir=Path.Combine(home,"Diagnostics");
        if(Directory.Exists(dir))lastZip=Directory.GetFiles(dir,"V11.2-*.zip").OrderByDescending(x=>File.GetLastWriteTimeUtc(x)).FirstOrDefault();
        path.AccessibleName="Dossier du jeu";
        path.BorderStyle=BorderStyle.None;path.BackColor=Skin.C(0x171d28);path.ForeColor=Skin.Text;
        path.TabIndex=0;path.Font=new Font("Segoe UI",14*scale,FontStyle.Regular,GraphicsUnit.Pixel);
        path.SetBounds(Px(44),Px(194)+(Px(45)-path.PreferredHeight)/2,Px(490),path.PreferredHeight);
        string game=Path.Combine(home,"jeu-112.txt");
        if(!File.Exists(game))game=Path.Combine(home,"game-dir.txt");
        if(File.Exists(game))path.Text=File.ReadAllText(game).Trim();
        path.Enter += delegate { if (placeholder){ path.Clear();placeholder=false;path.ForeColor=Skin.Text; } };
        path.Leave += delegate { Cue(); };
        path.TextChanged += delegate { if(!busy && !placeholder) Ready(); };
        path.AllowDrop=true;
        path.DragEnter+=delegate(object sender,DragEventArgs e){ if(e.Data.GetDataPresent(DataFormats.FileDrop))e.Effect=DragDropEffects.Copy; };
        path.DragDrop+=delegate(object sender,DragEventArgs e){
            var d=e.Data.GetData(DataFormats.FileDrop) as string[];
            if(d!=null&&d.Length>0) SetPath(Directory.Exists(d[0])?d[0]:Path.GetDirectoryName(d[0]));
        };
        Controls.Add(path);Cue();
        for(int i=0;i<actions.Length;i++){
            var button=new OxButton(i,this);button.Bounds=Area(Skin.Buttons[i]);
            button.Click+=ClickAction;Controls.Add(button);actions[i]=button;
        }
        hint.SetToolTip(actions[3],"Option de la V11. Décoche pour utiliser Streamline sans module tiers si ta carte le permet.");
        hint.SetToolTip(actions[4],"Prépare le cache séparé de la V11.2. À faire une fois avant de jouer.");
        hint.SetToolTip(actions[7],"Enregistre une copie du dernier bilan et des informations techniques. Aucun envoi automatique.");
        hint.SetToolTip(actions[8],"Essaie une autre méthode de calcul des ombres du soleil. Le moteur Wave32 reste actif dans les deux cas.");
        hint.SetToolTip(actions[9],"Adapte les lectures à la RAM disponible. Les blocs repérés en jeu servent au lancement suivant.");
        hint.SetToolTip(actions[10],"Réduit les performances. Active cette mesure uniquement pour un diagnostic.");
        hint.SetToolTip(actions[11],"Ouvre les journaux bruts, à garder privés. Le diagnostic peut être exporté séparément.");
        hint.SetToolTip(path,"Sélectionne le dossier du jeu ou dépose-le ici.");
        AcceptButton=actions[5];
        timer.Interval=140;timer.Tick+=delegate {tick++;if((tick%7)==0) CheckLog();Invalidate(Area(new Rectangle(26,506,658,13)));};
        FormClosing+=delegate(object sender,FormClosingEventArgs e){
            if(busy && e.CloseReason==CloseReason.UserClosing){
                e.Cancel=true;WindowState=FormWindowState.Minimized;
            }
        };
        RefreshButtons();Ready();
        Shown+=delegate { if(placeholder)actions[0].Select();else actions[5].Select(); };
    }
    protected override void Dispose(bool disposing) {
        if(disposing){timer.Dispose();hint.Dispose();if(hero!=null)hero.Dispose();}
        base.Dispose(disposing);
    }
    void Cue(){if(String.IsNullOrWhiteSpace(path.Text)){placeholder=true;path.ForeColor=Skin.Dim;path.Text="Choisir le dossier contenant MicrosoftGame.config";}}
    string Game(){return placeholder?"":path.Text.Trim().Trim('"');}
    void SetPath(string p){placeholder=false;path.ForeColor=Skin.Text;path.Text=p;path.SelectionStart=path.TextLength;path.ScrollToCaret();Ready();}
    void Ready(){
        if(busy)return;
        SetStatus(Game().Length==0?"Sélectionne le dossier du jeu pour commencer.":"Premier lancement ? Prépare les shaders, puis clique sur Jouer.",0,false);
    }
    void SetStatus(string s,int percent,bool isError) {
        status=s;progress=percent;error=isError;Invalidate(Area(new Rectangle(15,502,682,121)));
    }
    void RefreshButtons(){
        for(int i=0;i<actions.Length;i++){
            actions[i].Enabled=i==6 || i==11 || (i==7?!busy&&File.Exists(lastZip):!busy);
            actions[i].Invalidate();
        }
        actions[3].AccessibleName=Skin.Names[3]+(compat?" activé":" désactivé");
        actions[1].AccessibleName="DLSS ×2"+(mode==2?" sélectionné":"");
        actions[2].AccessibleName="DLSS ×3"+(mode==3?" sélectionné":"");
        actions[5].AccessibleName="Jouer en ×"+mode;
        for(int i=8;i<=10;i++)actions[i].AccessibleName=Skin.Names[i]+(CheckedOption(i)?" oui":" non");
        path.ReadOnly=busy;path.AllowDrop=!busy;
    }
    protected override void OnPaint(PaintEventArgs e){
        base.OnPaint(e);
        if(hero==null)return;
        e.Graphics.DrawImageUnscaled(hero,0,0);
        e.Graphics.ScaleTransform(scale,scale);
        Skin.Layout(e.Graphics,true,busy,error,status??"",progress,tick);
    }
    void ClickAction(object sender,EventArgs args){
        try {
            int id=((OxButton)sender).Key;
            if(id==0) {
                using(var picker=new FolderBrowserDialog()){
                    picker.Description="Choisis le dossier contenant MicrosoftGame.config et les fichiers du jeu.";
                    picker.ShowNewFolderButton=false;
                    if(Directory.Exists(Game()))picker.SelectedPath=Game();
                    if(picker.ShowDialog(this)==DialogResult.OK)SetPath(picker.SelectedPath);
                }
            } else if(id==1||id==2||id==3) {
                if(id==3)compat=!compat;else mode=id+1;
                Store();RefreshButtons();
                SetStatus(!compat?"Mode natif. La prise en charge dépend de la carte NVIDIA.":mode==3?"Le ×3 est expérimental. En cas de saccades, essaie le ×2.":"DLSS ×2 sélectionné.",0,false);
            } else if(id==4||id==5) {
                if(!busy)StartSession(id==4);
            } else if(id==6)Process.Start(new ProcessStartInfo(home){UseShellExecute=true});
            else if(id==7)SaveReport();
            else if(id==11) {
                var logs=Path.Combine(home,"logs");
                Directory.CreateDirectory(logs);
                Process.Start(new ProcessStartInfo(logs){UseShellExecute=true});
            } else if(id>=8 && id<=10 && !busy) {
                trials[id-8]=!trials[id-8];RefreshButtons();
                SetStatus(id==10 && trials[2]?"Mesure GPU activée. Elle réduit les performances.":!trials.Any(x=>x)?"Moteur 11.2, options désactivées.":(trials[id-8]?"Option activée • ":"Option désactivée • ")+Skin.Names[id],0,false);
            }
        } catch(Exception ex){Alert(ex.Message);}
    }
    void Store(){File.WriteAllLines(Path.Combine(home,"Choix-essai-11-2.txt"),new[]{mode.ToString(),compat?"1":"0"});}
    void Alert(string msg){
        SetStatus(msg,0,true);
        MessageBox.Show(this,msg,"Larp by Ox",MessageBoxButtons.OK,MessageBoxIcon.Warning);
    }
    void SaveReport(){
        if(!File.Exists(lastZip)){RefreshButtons();Alert("Aucun diagnostic disponible.");return;}
        using(var box=new SaveFileDialog()){
            box.Title="Exporter le dernier diagnostic";
            box.Filter="Archive ZIP|*.zip";box.DefaultExt="zip";box.AddExtension=true;box.OverwritePrompt=true;
            box.FileName="Ox-"+Path.GetFileName(lastZip);
            if(box.ShowDialog(this)!=DialogResult.OK)return;
            if(!String.Equals(box.FileName,lastZip,StringComparison.OrdinalIgnoreCase))File.Copy(lastZip,box.FileName,true);
            SetStatus("Diagnostic enregistré. Tu peux envoyer ce ZIP à Ox.",100,false);
        }
    }
    void CheckLog(){
        if(!busy || currentLog==null || reported)return;
        try {
            using(var f=new FileStream(currentLog,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete)){
                if(f.Length<offset)offset=0;
                f.Position=offset;
                var b=new byte[65536];int n;bool ready=false;
                while((n=f.Read(b,0,b.Length))>0){
                    string s=Encoding.UTF8.GetString(b,0,n);
                    if(s.Contains("the title gets its input") || s.Contains("the title's render phases are built"))ready=true;
                    if(ready)break;
                    if(n==b.Length)f.Position-=96;
                }
                offset=Math.Max(0,f.Position-96);
                if(ready && !preparing){currentLog=null;SetStatus("Jeu en cours. Le diagnostic sera prêt à la fermeture.",100,false);return;}
                var elapsed=DateTime.UtcNow-began;
                SetStatus((preparing?"Préparation des pipelines connus":"Démarrage et préparation des shaders")+"   ·   "+elapsed.ToString(@"mm\:ss"),-1,false);
            }
        }catch(IOException){}catch(UnauthorizedAccessException){}
    }
    void ReadMessage(string line){
        string[] m=line.Split(new[]{'|'},4);
        int n;if (m.Length!=4||m[0]!="OX"||!Int32.TryParse(m[2],out n))return;
        if(m[1]=="RUN"||m[1]=="ZIP"){
            if(!Regex.IsMatch(m[3],@"^V11\.2-(fluide|triple|preparer)-[0-9-]+$"))return;
            if(m[1]=="RUN"){currentLog=Path.Combine(home,"logs",m[3]+".log");began=DateTime.UtcNow;}
            else {lastZip=Path.Combine(home,"Diagnostics",m[3]+".zip");currentLog=null;}
            return;
        }
        if(m[1]=="ERR"){lastError=m[3];reported=true;}
        if(m[1]=="OK")reported=true;
        if(m[3].Contains("diagnostic local"))currentLog=null;
        SetStatus(m[3],Math.Min(n,100),m[1]=="ERR");
    }
    int Run(string game,int factor,bool useCompat,bool pre){
        foreach(var pair in Integrity.Files){
            string file=Path.Combine(files,pair.Key);
            if(!File.Exists(file))throw new IOException("Fichier manquant • "+pair.Key+". Extrais le ZIP en entier.");
            using(var sha=SHA256.Create())using(var stream=File.OpenRead(file)){
                if(BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","")!=pair.Value)
                    throw new InvalidDataException("Fichier modifié dans la V11.2 • "+pair.Key+". Extrais de nouveau le ZIP original.");
            }
        }
        var ps=Path.Combine(Environment.SystemDirectory,"WindowsPowerShell","v1.0","powershell.exe");
        var si=new ProcessStartInfo(ps) {
            WorkingDirectory=files,UseShellExecute=false,CreateNoWindow=true,
            RedirectStandardOutput=true,RedirectStandardError=true,StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8,
            Arguments="-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+Path.Combine(files,"Session.ps1")+"\" -Action "+(pre?"Preparer":"Jouer")+" -Factor "+factor+" -Compat "+(useCompat?1:0)
                +" -Faces "+(trials[0]?1:0)+" -Lecture "+(trials[1]?1:0)+" -Mesure "+(trials[2]?1:0)
        };
        foreach(string key in si.EnvironmentVariables.Keys.Cast<string>().ToArray())
            if(key.StartsWith("LARP_",StringComparison.OrdinalIgnoreCase))si.EnvironmentVariables.Remove(key);
        si.EnvironmentVariables["OX_GAME_DIR"]=game;
        si.EnvironmentVariables["POWERSHELL_TELEMETRY_OPTOUT"]="1";
        using (var proc=new Process {StartInfo=si}){
            proc.OutputDataReceived+=delegate(object obj,DataReceivedEventArgs e){
                if(e.Data!=null && e.Data.StartsWith("OX|",StringComparison.Ordinal)) {
                    var line=e.Data; Invoke(new Action(delegate {ReadMessage(line);}));
                }
            };
            proc.Start();proc.BeginOutputReadLine();
            string errs=proc.StandardError.ReadToEnd();
            proc.WaitForExit();
            if(errs.Length>0)try{File.WriteAllText(Path.Combine(home,"Lanceur-erreur.txt"),errs);}catch(IOException){}
            return proc.ExitCode;
        }
    }
    async void StartSession(bool pre) {
        try {
            string game=Game();
            if(!Path.IsPathRooted(game)||!Directory.Exists(game)){
                Alert("Choisis un dossier de jeu existant avec le bouton Parcourir.");return;
            }
            game=Path.GetFullPath(game);Store();
            if(compat && !pre && !File.Exists(Path.Combine(home,"bin-112","mfg","MFGUnlocker.dll"))){
                if(MessageBox.Show(this,"La V11.2 réutilise MFG Unlocker 1.7.3 ou le télécharge depuis le projet de dashdogy, puis le charge dans LARP. C’est un module tiers.\n\nContinuer avec ce module ? Pour utiliser uniquement le mode natif, décoche la case de compatibilité.","Larp by Ox   •   Compatibilité",MessageBoxButtons.OKCancel,MessageBoxIcon.Information)!=DialogResult.OK)return;
            }
            preparing=pre;busy=true;reported=false;offset=0;lastError=null;currentLog=null;
            RefreshButtons();timer.Start();SetStatus("Vérification de la V11.2…",-1,false);
            int code=await Task.Run(()=>Run(game,mode,compat,pre));
            if(!reported || code!=0)Alert(lastError??("Démarrage interrompu (code "+code+"). Vérifie le dossier local et les fichiers extraits."));
        } catch(Exception ex){Alert(ex.Message);}
        finally {timer.Stop();busy=false;currentLog=null;RefreshButtons();Invalidate();}
    }
}
}
