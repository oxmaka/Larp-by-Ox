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
[assembly: AssemblyDescription("Lanceur V11.3 pour LARP 0.6.3")]
[assembly: AssemblyCompany("Ox")]
[assembly: AssemblyVersion("11.3.0.0")]
[assembly: AssemblyFileVersion("11.3.0.0")]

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
        app=form; Key=id; AccessibleName=Skin.Names[id]; TabIndex=Array.IndexOf(new int[]{18,19,16,0,1,2,3,12,13,14,15,4,5,17,20,21,22,23,24,25,8,9,10,26,6,11,7},id)+1; if(TabIndex>=4)TabIndex++; Cursor=Cursors.Hand;
        SetStyle(ControlStyles.UserPaint|ControlStyles.AllPaintingInWmPaint|ControlStyles.OptimizedDoubleBuffer,true);
        FlatStyle=FlatStyle.Flat;FlatAppearance.BorderSize=0;UseVisualStyleBackColor=false;BackColor=Skin.Bg;
    }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(Skin.Bg);
        e.Graphics.ScaleTransform(Width/(float)Skin.Buttons[Key].Width,Height/(float)Skin.Buttons[Key].Height);
        Skin.Button(e.Graphics,Key,hover,Focused&&ShowFocusCues,Enabled,app.Mode,app.Compat,app.Busy,app.CheckedOption(Key),app.Choice(Key));
    }
    protected override void OnMouseEnter(EventArgs e){hover=true;Invalidate();base.OnMouseEnter(e);}
    protected override void OnMouseLeave(EventArgs e){hover=false;Invalidate();base.OnMouseLeave(e);}
}
internal sealed class Launcher : Form {
    readonly string files=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Programme");
    readonly string home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Larp by Ox","V11");
    readonly OxButton[] actions = new OxButton[Skin.Buttons.Length];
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
    int heightChoice=1080;
    bool fullscreen=true, menyoo, settings;
    readonly int[] pick=(int[])Skin.Defaults.Clone();
    string settingsMessage="Les modifications sont enregistrées automatiquement.";
    bool saveFailed;
    public int Choice(int id){return id>=20 && id<=25?pick[id-20]:0;}
    bool IsShadow(){
        return heightChoice==1080 && mode==2 && fullscreen && compat && trials[0] && trials[1] && !trials[2] && pick.SequenceEqual(Skin.Defaults);
    }
    string Summary(){
        return heightChoice+"p   /   DLSS ×"+mode+"   /   "+Skin.Choices[0][pick[0]].Split('·')[0].Trim()+"   /   "+
            (pick[3]==0?"Lecture adaptative":Skin.Choices[3][pick[3]]+" en lecture")+(trials[2]?"   /   Mesure GPU":"");
    }
    void ShowTab(bool open){
        if(busy)return;
        settings=open;AcceptButton=open?null:actions[5];
        RefreshButtons();actions[open?19:18].Focus();
    }
    void PickSetting(int id) {
        int k=id-20;
        var list=new ContextMenuStrip();
        for(int i=0;i<Skin.Choices[k].Length;i++){
            int index=i;
            var option=new ToolStripMenuItem(Skin.Choices[k][i]);
            option.Checked=index==pick[k];
            option.Click+=delegate { if(!busy){pick[k]=index;Store();RefreshButtons();} };
            list.Items.Add(option);
        }
        list.Closed+=delegate { if(!IsDisposed && IsHandleCreated)BeginInvoke(new Action(list.Dispose)); };
        list.Show(actions[id],new Point(0,actions[id].Height));
    }
    public bool CheckedOption(int id) {
        if(id==12 || id==13)return heightChoice==(id==12?1080:1440);
        if(id==14)return fullscreen;
        if(id==15)return menyoo;
        if(id==18 || id==19)return id==(settings?19:18);
        return id>=8 && id<=10 && trials[id-8];
    }
    DateTime began;
    public bool Busy { get { return busy; } }
    public bool Compat { get { return compat; } }
    public int Mode { get { return mode; } }
    int Px(int v) { return (int)Math.Round(v*scale); }
    Rectangle Area(Rectangle r) { return new Rectangle(Px(r.X),Px(r.Y),Px(r.Width),Px(r.Height)); }
    public Launcher() {
        Text="Larp by Ox   •   V11.3";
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
        string cfg=Path.Combine(home,"Choix-113.txt");
        bool current=File.Exists(cfg);
        if(!current)cfg=Path.Combine(home,"Choix-options-112.txt");
        bool own=File.Exists(cfg);
        if(!own)cfg=Path.Combine(home,"Choix-essai-11-2.txt");
        if(!File.Exists(cfg))cfg=Path.Combine(home,"Choix.txt");
        if(File.Exists(cfg)){
            var line=File.ReadAllLines(cfg);
            if(line.Length>=2){mode=line[0]=="3"?3:2;compat=line[1]!="0";}
            if(own && line.Length>=4){heightChoice=line[2]=="1440"?1440:1080;fullscreen=line[3]=="1";}
            if(current && line.Length==6+pick.Length){
                trials[0]=line[4]!="0";trials[1]=line[5]!="0";
                for(int k=0;k<pick.Length;k++){
                    int value;
                    if(int.TryParse(line[6+k],out value) && value>=0 && value<Skin.Choices[k].Length)pick[k]=value;
                }
            }
        }
        var dir=Path.Combine(home,"Diagnostics");
        if(Directory.Exists(dir))lastZip=Directory.GetFiles(dir,"V11.3-*.zip").OrderByDescending(x=>File.GetLastWriteTimeUtc(x)).FirstOrDefault();
        path.AccessibleName="Dossier du jeu";
        path.BorderStyle=BorderStyle.None;path.BackColor=Skin.C(0x171d28);path.ForeColor=Skin.Text;
        path.TabIndex=4;path.Font=new Font("Segoe UI",14*scale,FontStyle.Regular,GraphicsUnit.Pixel);
        path.SetBounds(Px(44),Px(233)+(Px(45)-path.PreferredHeight)/2,Px(490),path.PreferredHeight);
        string game=Path.Combine(home,"jeu-options-112.txt");
        if(!File.Exists(game))game=Path.Combine(home,"jeu-112.txt");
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
        hint.SetToolTip(actions[4],"Prépare les shaders. Le cache de la V11.2 est conservé.");
        hint.SetToolTip(actions[7],"Enregistre une copie du dernier bilan et des informations techniques. Aucun envoi automatique.");
        hint.SetToolTip(actions[8],"Essaie une autre méthode de calcul des ombres du soleil. Le moteur Wave32 reste actif dans les deux cas.");
        hint.SetToolTip(actions[9],"Adapte les lectures à la RAM disponible. Les blocs repérés en jeu servent au lancement suivant.");
        hint.SetToolTip(actions[10],"Réduit les performances. Active cette mesure uniquement pour un diagnostic.");
        hint.SetToolTip(actions[11],"Ouvre les journaux bruts, à garder privés. Le diagnostic peut être exporté séparément.");
        hint.SetToolTip(actions[12],"Sortie 1920 × 1080. Recommandé sur un écran Full HD.");
        hint.SetToolTip(actions[13],"Sortie 2560 × 1440. Demande plus de travail au GPU.");
        hint.SetToolTip(actions[14],"Coche pour ouvrir le jeu en plein écran sans bordure. Décoche pour jouer en fenêtre.");
        hint.SetToolTip(actions[15],"Menyoo DX12 de joeplenty, pour cette partie solo. Premier téléchargement de 93 Mo. Touche Inser par défaut.");
        hint.SetToolTip(actions[16],"Vérifie les versions stables de Larp by Ox sur GitHub. Tu choisis si tu veux installer.");
        hint.SetToolTip(actions[17],"Rétablit le plein écran 1080p, le DLSS ×2, la compatibilité MFG et le profil de lecture Shadow. Le chemin du jeu est conservé.");
        hint.SetToolTip(actions[20],"Une résolution interne élevée demande davantage de calcul au GPU.");
        hint.SetToolTip(actions[21],"Renforce les contours de l’image après le DLSS.");
        hint.SetToolTip(actions[22],"Limite les threads qui préparent les commandes de rendu.");
        hint.SetToolTip(actions[23],"En adaptatif, deux lecteurs peuvent aider les quatre premiers selon l’attente et les ressources disponibles.");
        hint.SetToolTip(actions[24],"Réutilise des blocs déjà décompressés en RAM. La limite appliquée dépend de la mémoire libre.");
        hint.SetToolTip(actions[25],"Lit les zones repérées aux sessions précédentes si le chargement anticipé est coché.");
        hint.SetToolTip(path,"Sélectionne le dossier du jeu ou dépose-le ici.");
        AcceptButton=actions[5];
        timer.Interval=140;timer.Tick+=delegate {tick++;if((tick%7)==0) CheckLog();Invalidate(Area(new Rectangle(26,638,658,13)));};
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
        status=s;progress=percent;error=isError;Invalidate(Area(new Rectangle(15,634,682,121)));
    }
    void RefreshButtons(){
        for(int i=0;i<actions.Length;i++){
            actions[i].Enabled=i==6 || i==11 || (i==7?!busy&&File.Exists(lastZip):!busy);
            actions[i].Invalidate();
        }
        actions[3].AccessibleName=Skin.Names[3]+(compat?" activé":" désactivé");
        actions[1].AccessibleName="DLSS ×2"+(mode==2?" sélectionné":"");
        actions[2].AccessibleName="DLSS ×3"+(mode==3?" sélectionné":"");
        for(int i=0;i<pick.Length;i++)actions[20+i].AccessibleName=Skin.Names[20+i]+" "+Skin.Choices[i][pick[i]];
        actions[25].Enabled=!busy && trials[1];
        path.Visible=!settings;
        for(int i=0;i<actions.Length;i++)actions[i].Visible=Skin.Show(i,settings);
        Invalidate();
        actions[5].AccessibleName="Jouer en ×"+mode;
        for(int i=8;i<=10;i++)actions[i].AccessibleName=Skin.Names[i]+(CheckedOption(i)?" oui":" non");
        for(int i=12;i<=15;i++)actions[i].AccessibleName=Skin.Names[i]+(CheckedOption(i)?" oui":" non");
        path.ReadOnly=busy;path.AllowDrop=!busy;
    }
    protected override void OnPaint(PaintEventArgs e){
        base.OnPaint(e);
        if(hero==null)return;
        e.Graphics.DrawImageUnscaled(hero,0,0);
        e.Graphics.ScaleTransform(scale,scale);
        Skin.Layout(e.Graphics,true,busy,settings?saveFailed:error,settings?settingsMessage:(status??""),progress,tick,settings,IsShadow(),Summary());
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
            else if(id==16){ShowTab(false);CheckUpdates();}
            else if(id==18 || id==19 || id==26)ShowTab(id==19);
            else if(id>=20 && id<=25 && !busy)PickSetting(id);
            else if(id==17 && !busy){
                heightChoice=1080;fullscreen=true;mode=2;compat=true;
                trials[0]=trials[1]=true;trials[2]=false;
                Skin.Defaults.CopyTo(pick,0);
                Store();RefreshButtons();
                if(!saveFailed)settingsMessage="Profil Shadow appliqué. Tu peux modifier chaque option.";
                SetStatus("Profil Shadow appliqué • Plein écran 1080p et DLSS ×2.",0,false);
            }
            else if(id==11) {
                var logs=Path.Combine(home,"logs");
                Directory.CreateDirectory(logs);
                Process.Start(new ProcessStartInfo(logs){UseShellExecute=true});
            } else if(id>=12 && id<=15 && !busy) {
                if(id==15){
                    menyoo=!menyoo;
                    SetStatus(menyoo?"Menyoo pour la prochaine partie solo. Pense à sauvegarder avant de jouer.":"Menyoo désactivé.",0,false);
                } else {
                    if(id==14)fullscreen=!fullscreen;
                    else heightChoice=id==13?1440:1080;
                    Store();
                    SetStatus((heightChoice==1440?"2560 × 1440":"1920 × 1080")+(fullscreen?"  •  Plein écran sans bordure":"  •  Fenêtré")+(heightChoice==1440?"  •  Charge GPU plus élevée.":""),0,false);
                }
                RefreshButtons();
            } else if(id>=8 && id<=10 && !busy) {
                trials[id-8]=!trials[id-8];Store();RefreshButtons();
                SetStatus(id==10 && trials[2]?"Mesure GPU activée. Elle réduit les performances.":!trials.Any(x=>x)?"Options désactivées.":(trials[id-8]?"Option activée • ":"Option désactivée • ")+Skin.Names[id],0,false);
            }
        } catch(Exception ex){Alert(ex.Message);}
    }
    // Long-running downloads and verification stay off the UI thread.
    string RunUpdate(string args) {
        foreach(string name in new[]{"Update.ps1","Installation.ps1"}) {
            string key=Integrity.Files[name];
            using(var sha=SHA256.Create())using(var stream=File.OpenRead(Path.Combine(files,name))){
                if(BitConverter.ToString(sha.ComputeHash(stream)).Replace("-","")!=key)
                    throw new InvalidDataException("Le fichier "+name+" a changé. Extrais de nouveau le ZIP.");
            }
        }
        var ps=Path.Combine(Environment.SystemDirectory,"WindowsPowerShell","v1.0","powershell.exe");
        var si=new ProcessStartInfo(ps) {
            WorkingDirectory=AppDomain.CurrentDomain.BaseDirectory,UseShellExecute=false,CreateNoWindow=true,
            RedirectStandardOutput=true,RedirectStandardError=true,StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8,
            Arguments="-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+Path.Combine(files,"Update.ps1")+"\" "+args
        };
        using(var proc=new Process {StartInfo=si}){
            proc.Start();
            proc.BeginErrorReadLine();
            string row, result=null;
            while((row=proc.StandardOutput.ReadLine())!=null) {
                var m=row.Split(new[]{'|'},4);
                int n;
                if(m.Length!=4||m[0]!="OX"||!Int32.TryParse(m[2],out n))continue;
                if(m[1]=="RESTART" && args.StartsWith("-Mode Install ",StringComparison.Ordinal))return "RESTART";
                if(m[1]=="UPDATE" && args=="-Mode Check")result=m[3];
                if(m[1]=="ERR")throw new IOException(m[3]);
                if(m[1]=="OK")result="OK";
                if(m[1]=="OK"||m[1]=="INFO"){
                    string msg=m[3];int pct=n;
                    Invoke(new Action(delegate { SetStatus(msg,pct,false); }));
                }
            }
            proc.WaitForExit();
            if(proc.ExitCode!=0||result==null)throw new IOException("Vérification interrompue. Vérifie ta connexion et les droits du dossier.");
            return result;
        }
    }
    async void CheckUpdates(){
        if(busy)return;
        bool restart=false;
        try {
            busy=true;currentLog=null;RefreshButtons();timer.Start();SetStatus("Recherche sur GitHub • oxmaka/Larp-by-Ox…",-1,false);
            string offer=await Task.Run(()=>RunUpdate("-Mode Check"));
            if(offer=="OK")return;
            var version=Regex.Match(offer,@"^(v[0-9]{1,4}\.[0-9]{1,4}(?:\.[0-9]{1,4})?) ([a-fA-F0-9]{64}) ([0-9]{1,10})$");
            if(!version.Success)throw new IOException("Réponse de mise à jour non reconnue.");
            string tag=version.Groups[1].Value,hash=version.Groups[2].Value;
            string size=(Int64.Parse(version.Groups[3].Value)/1000000.0).ToString("0.#");
            string prompt="Larp by Ox "+tag+" est disponible sur GitHub ("+size+" Mo).\n\nDépôt officiel   oxmaka/Larp-by-Ox\nVersion locale   "+Assembly.GetExecutingAssembly().GetName().Version.ToString(3)+"\n\nLe lanceur vérifiera le ZIP, conservera sa version actuelle et redémarrera automatiquement. Tes données de jeu restent en place.\n\nInstaller la mise à jour maintenant ?";
            SetStatus("Mise à jour disponible • "+tag,0,false);
            if(MessageBox.Show(this,prompt,"Mise à jour de Larp by Ox",MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes){
                SetStatus("Mise à jour reportée. Tu peux continuer à jouer.",0,false);return;
            }
            Store();
            string args="-Mode Install -LauncherPid "+Process.GetCurrentProcess().Id+" -ExpectedTag "+tag+" -ExpectedHash "+hash;
            SetStatus("Vérification de la publication "+tag+"…",-1,false);
            restart=await Task.Run(()=>RunUpdate(args))=="RESTART";
        } catch(Exception ex){Alert(ex.Message);}
        finally {
            timer.Stop();busy=false;
            if(restart)Close();
            else {RefreshButtons();Invalidate();}
        }
    }
    void Store(){
        var values=new[]{mode.ToString(),compat?"1":"0",heightChoice.ToString(),fullscreen?"1":"0",trials[0]?"1":"0",trials[1]?"1":"0"}.Concat(pick.Select(n=>n.ToString())).ToArray();
        string file=Path.Combine(home,"Choix-113.txt");
        string temp=file+".tmp";
        try {
            File.WriteAllLines(temp,values);
            if(File.Exists(file))File.Replace(temp,file,null);else File.Move(temp,file);
            settingsMessage=trials[2]?"Mesure GPU active pour la prochaine partie uniquement.":"Modifications enregistrées automatiquement.";
            saveFailed=false;
        } catch(Exception ex){
            saveFailed=true; settingsMessage="Échec de l’enregistrement des réglages.";
            Alert(settingsMessage+" "+ex.Message);
        }
    }
    string SettingsArgs(){
        return " -Echelle "+new[]{667,770,875,1000}[pick[0]]+" -Nettete "+pick[1]+
            " -Rendu "+new[]{0,3,4,5}[pick[2]]+" -Lecteurs "+new[]{0,4,5,6}[pick[3]]+
            " -CacheMo "+new[]{0,192,384,512,768}[pick[4]]+" -PrelectureMo "+new[]{-1,0,256,512,768,1024}[pick[5]];
    }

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
            if(!Regex.IsMatch(m[3],@"^V11\.3-(fluide|triple|preparer)-[0-9-]+$"))return;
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
                    throw new InvalidDataException("Fichier modifié dans la V11.3 • "+pair.Key+". Extrais de nouveau le ZIP original.");
            }
        }
        var ps=Path.Combine(Environment.SystemDirectory,"WindowsPowerShell","v1.0","powershell.exe");
        var si=new ProcessStartInfo(ps) {
            WorkingDirectory=files,UseShellExecute=false,CreateNoWindow=true,
            RedirectStandardOutput=true,RedirectStandardError=true,StandardOutputEncoding=Encoding.UTF8,StandardErrorEncoding=Encoding.UTF8,
            Arguments="-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \""+Path.Combine(files,"Session.ps1")+"\" -Action "+(pre?"Preparer":"Jouer")+" -Factor "+factor+" -Compat "+(useCompat?1:0)
                +" -Faces "+(trials[0]?1:0)+" -Lecture "+(trials[1]?1:0)+" -Mesure "+(trials[2]?1:0)
                 +SettingsArgs()+" -Hauteur "+heightChoice+" -PleinEcran "+(fullscreen?1:0)+" -Menyoo "+(menyoo&&!pre?1:0)
        };
        foreach(string key in si.EnvironmentVariables.Keys.Cast<string>().ToArray())
            if(key.StartsWith("LARP_",StringComparison.OrdinalIgnoreCase)||key.StartsWith("MENYOO_",StringComparison.OrdinalIgnoreCase))si.EnvironmentVariables.Remove(key);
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
            if(compat && !pre && !File.Exists(Path.Combine(home,"bin-113","mfg","MFGUnlocker.dll"))){
                if(MessageBox.Show(this,"La V11.3 réutilise MFG Unlocker 1.7.3 ou le télécharge depuis le projet de dashdogy, puis le charge dans LARP. C’est un module tiers.\n\nContinuer avec ce module ? Pour utiliser uniquement le mode natif, décoche la case de compatibilité.","Larp by Ox   •   Compatibilité",MessageBoxButtons.OKCancel,MessageBoxIcon.Information)!=DialogResult.OK)return;
            }
            if(menyoo && !pre && !File.Exists(Path.Combine(home,"bin-113","mods","MenyooDX12.dll"))){
                if(MessageBox.Show(this,"Menyoo DX12 v4.3.2 de joeplenty est un module tiers pour le jeu solo. Le lanceur va télécharger son archive GitHub (93 Mo), vérifier son empreinte et installer la version Trainer.\n\nFais une copie de tes sauvegardes avant de tester. La compatibilité avec le DLSS ×2 et ×3 reste à vérifier.\n\nInstaller et lancer avec Menyoo ?","Larp by Ox   •   Menyoo DX12",MessageBoxButtons.OKCancel,MessageBoxIcon.Information)!=DialogResult.OK){menyoo=false;SetStatus("Installation annulée. Menyoo désactivé.",0,false);return;}
            }
            preparing=pre;busy=true;reported=false;offset=0;lastError=null;currentLog=null;
            RefreshButtons();timer.Start();SetStatus("Vérification de la V11.3…",-1,false);
            int code=await Task.Run(()=>Run(game,mode,compat,pre));
            if(!reported || code!=0)Alert(lastError??("Démarrage interrompu (code "+code+"). Vérifie le dossier local et les fichiers extraits."));
        } catch(Exception ex){Alert(ex.Message);}
        finally {timer.Stop();if(busy && !pre){menyoo=false;trials[2]=false;settingsMessage="Les modifications sont enregistrées automatiquement.";}busy=false;currentLog=null;RefreshButtons();Invalidate();}
    }
}
}
