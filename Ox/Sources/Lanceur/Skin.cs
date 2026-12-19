// Larp by Ox • V11 • GPL-3.0-or-later
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;

namespace Ox {
internal static class Skin {
    public const int W=714, H=814;
    public static Color C(int x) { return Color.FromArgb(255,(x>>16)&255,(x>>8)&255,x&255); }
    public static Color Bg=C(0x10141d), Panel=C(0x1a202d), Stroke=C(0x354053), Text=C(0xf4f6fb), Note=C(0xb1bbca), Mint=C(0x6aefd4), Deep=C(0x09201f), Dim=C(0x828da0);
    public static void Quality(Graphics g) {
        g.SmoothingMode=SmoothingMode.AntiAlias;
        g.TextRenderingHint=TextRenderingHint.AntiAliasGridFit;
        g.PixelOffsetMode=PixelOffsetMode.HighQuality;
    }
    static void Label(Graphics g,string s,float x,float y,float w,float h,float px,Color c,bool bold=false,bool center=false) {
        using (var f=new Font("Segoe UI",px,bold ? FontStyle.Bold : FontStyle.Regular, GraphicsUnit.Pixel))
        using (var b=new SolidBrush(c))
        using (var sf=(StringFormat)StringFormat.GenericTypographic.Clone()) {
            sf.Trimming=StringTrimming.EllipsisCharacter;
            sf.FormatFlags=StringFormatFlags.NoWrap;
            sf.LineAlignment=StringAlignment.Center;
            sf.Alignment=center?StringAlignment.Center:StringAlignment.Near;
            g.DrawString(s,f,b,new RectangleF(x,y,w,h),sf);
        }
    }
    static void Fill(Graphics g,Color c,float x,float y,float w,float h) {
        using(var b=new SolidBrush(c))g.FillRectangle(b,x,y,w,h);
    }
    static void Line(Graphics g,Color c,float x,float y,float u,float v,float width=1) {
        using(var p=new Pen(c,width))g.DrawLine(p,x,y,u,v);
    }
    static void Poly(Graphics g,Color c,params PointF[] pts) {
        using(var b=new SolidBrush(c))g.FillPolygon(b,pts);
    }
    static void Box(Graphics g,Color bg,Color edge,float x,float y,float w,float h,float radius) {
        using(var path=new GraphicsPath())using(var b=new SolidBrush(bg))using(var p=new Pen(edge,1)) {
            float d=2*radius;
            path.AddArc(x,y,d,d,180,90);path.AddArc(x+w-d,y,d,d,270,90);
            path.AddArc(x+w-d,y+h-d,d,d,0,90);path.AddArc(x,y+h-d,d,d,90,90);path.CloseFigure();
            g.FillPath(b,path);g.DrawPath(p,path);
        }
    }
    static void Palm(Graphics g,float x,float y,float height,int lean,Color ink) {
        var state=g.Save();
        g.TranslateTransform(x,y);g.ScaleTransform(height/90f*lean,height/90f);
        using(var p=new Pen(ink,3.8f))g.DrawBezier(p,0,10,1,-34,5,-58,15,-90);
        g.TranslateTransform(15,-90);
        for(int i=0;i<9;i++){
            var s=g.Save();
            g.RotateTransform(new float[]{-146,-105,-73,-39,-9,27,64,126,174}[i]);
            float r=new float[]{36,26,24,32,41,38,28,30,40}[i];
            using(var path=new GraphicsPath())using(var b=new SolidBrush(ink)) {
                path.AddBezier(0,0,r*.31f,-10,r*.77f,-7,r,7);
                path.AddBezier(r,7,r*.55f,0,r*.3f,1,0,0);
                g.FillPath(b,path);
                for(int j=1;j<=7;j++){
                    float a=j/8f, u=r*a, v=-14*a*(1-a)+6*a*a*a;
                    Poly(g,ink,new PointF(u,v),new PointF(u+5,v+6-2*a),new PointF(u+2,v));
                }
            }
            g.Restore(s);
        }
        g.Restore(state);
    }
    // An original skyline drawn directly at the display resolution.
    public static void Banner(Graphics g) {
        var save=g.Save(); g.SetClip(new Rectangle(0,0,W,144));
        var sky=new Rectangle(0,0,W,145);
        using(var b=new LinearGradientBrush(sky,C(0x111931),C(0xff9880),90f)){
            var mix=new ColorBlend(5);
            mix.Colors=new[]{C(0x172042),C(0x513b78),C(0xb85487),C(0xfe9373),C(0x24203d)};
            mix.Positions=new[]{0f,.26f,.49f,.69f,1f}; b.InterpolationColors=mix; g.FillRectangle(b,sky);
        }
        var rand=new Random(19);
        for(int i=0;i<61;i++) Fill(g, Color.FromArgb(rand.Next(30,119),Text),rand.Next(251,W),rand.Next(2,56),1,1);
        for(int i=0;i<7;i++) Fill(g,Color.FromArgb(35,C(0xffbf99)),rand.Next(345,676),rand.Next(44,95),rand.Next(14,86),.85f);
        using(var sun=new LinearGradientBrush(new Rectangle(0,22,10,88),C(0xffedb5),C(0xff7c61),90f)) {
            var st=g.Save();using(var mask=new GraphicsPath()){
                mask.AddEllipse(483,23,92,92);g.SetClip(mask,CombineMode.Intersect);
                g.FillRectangle(sun,479,23,103,34);
                for(int j=0;j<8;j++)g.FillRectangle(sun,479,58+j*7,103,6-j*.45f);
            }g.Restore(st);
        }
        for(int layer=0;layer<2;layer++){
            for(int x=290;x<W;){
                int w=rand.Next(7,22), h=rand.Next(13,layer==0?45:33);
                if (Math.Abs(x-530)<39) h/=2;
                if(x>574 && x<632 && layer==0)h+=25;
                var c=layer==0?C(0x583561):C(0x271f42);
                Fill(g,c,x,108-h,w,h+1);
                if((x%4)==0) { Fill(g,c,x+w/4,103-h,w/2,6);Line(g,c,x+w/2,95-h,x+w/2,105-h); }
                for(int k=3;k<h-4;k+=4)for(int j=2;j<w-2;j+=4)
                    if(rand.Next(4)==0)Fill(g,Color.FromArgb(152,rand.Next(2)==0?C(0xffc48a):Mint),x+j,108-h+k,2,1);
                x+=w+1;
            }
        }
        var ink=C(0x111629);
        Fill(g,ink,0,106,W,40);
        Palm(g,680,119,78,-1,ink);Palm(g,645,118,55,-1,ink);Palm(g,386,122,67,1,ink);Palm(g,427,112,39,1,ink);
        for(int j=0;j<12;j++) {
            float y=109+rand.Next(35); Fill(g,Color.FromArgb(84,C(0x685494)),425+rand.Next(262),y,rand.Next(3,30),1.2f);
        }
        using(var road=new GraphicsPath()){
            road.AddBezier(535,106,492,113,757,126,451,149);
            road.AddLine(451,149,710,149);
            road.AddBezier(710,149,641,122,528,117,543,106);
            using(var b=new SolidBrush(C(0x2a233c)))g.FillPath(b,road);
        }
        foreach(int i in new[]{0,1,2,3}){
            using(var p=new Pen(new[]{C(0xff996f),C(0xee4773),C(0x61d7ce),C(0xb6fff5)}[i],1.2f)){
                if (i<2)g.DrawBezier(p,536+i*2,106,493+i*2,113,631+i*12,126,456+i*19,148);
                else g.DrawBezier(p,540+i,106,519+i,119,625+4*i,122,606+31*i,148);
            }
        }
        using(var fade=new LinearGradientBrush(new Rectangle(0,0,500,144),Bg,Color.Transparent,0f)){
            var mix=new ColorBlend(4);mix.Positions=new[]{0f,.47f,.78f,1f};mix.Colors=new[]{Bg,Bg,Color.FromArgb(145,Bg),Color.FromArgb(0,Bg)};fade.InterpolationColors=mix;
            g.FillRectangle(fade,0,0,500,144);
        }
        Label(g,"Larp",29,24,113,64,44,Text,true);
        Label(g,"by Ox",144,24,149,64,44,Mint,true);
        Box(g,C(0x1c2a35),C(0x375661),297,44,100,26,7);
        Label(g,"11.3",297,44,100,26,13,Mint,true,true);
        Label(g,"1080p  ·  1440p     /     NVIDIA RTX     /     Win64",32,87,370,23,14,Note);
        g.Restore(save);
    }
    public static readonly Rectangle[] Buttons={
        new Rectangle(558,233,126,45),new Rectangle(30,326,321,69),new Rectangle(363,326,321,69),
        new Rectangle(30,404,654,30),new Rectangle(30,662,250,51),new Rectangle(292,662,392,51),
        new Rectangle(27,757,144,36),new Rectangle(454,757,230,36),
        new Rectangle(30,563,189,33),new Rectangle(239,563,230,33),new Rectangle(30,617,265,33),
        new Rectangle(215,757,215,36),
        new Rectangle(30,480,102,36),new Rectangle(138,480,102,36),
        new Rectangle(257,482,200,33),new Rectangle(472,482,212,33),
        new Rectangle(443,152,241,36),new Rectangle(390,221,277,43),
        new Rectangle(30,152,142,36),new Rectangle(182,152,167,36),
        new Rectangle(30,325,318,40),new Rectangle(366,325,318,40),
        new Rectangle(30,407,318,40),new Rectangle(366,407,318,40),
        new Rectangle(30,489,318,40),new Rectangle(366,489,318,40),
        new Rectangle(30,704,654,45)};
    public static readonly string[] Names={"Parcourir","DLSS ×2","DLSS ×3","Activer MFG Unlocker, module tiers","Préparer les shaders","Jouer","Dossier local","Exporter le diagnostic","Ombres solaires","Chargement anticipé","Mesure GPU détaillée","Ouvrir les logs","1080p","1440p","Plein écran sans bordure","Menyoo DX12  ·  Inser","Vérifier les mises à jour","Appliquer le profil Shadow","Jouer","Réglages","Échelle de rendu DLSS","Netteté de l’image","Threads de rendu","Lecture des archives","Cache de décompression","Prélecture au démarrage","Retour à l’accueil"};
    public static readonly string[][] Choices={
        new[]{"66,7 %  ·  Qualité","77 %  ·  Ultra qualité","87,5 %  ·  Ox","100 %  ·  Natif"},
        new[]{"Désactivée","10 %","20 %","30 %","40 %","50 %"},
        new[]{"Automatique","3 maximum","4 maximum","5 maximum"},
        new[]{"Adaptative  ·  4 à 6","4 fixes","5 fixes","6 fixes"},
        new[]{"Automatique","192 Mo","384 Mo","512 Mo","768 Mo"},
        new[]{"Automatique","Désactivée","256 Mo","512 Mo","768 Mo","1 024 Mo"}
    };
    public static readonly int[] Defaults={2,2,2,0,0,0};
    public static bool Show(int id,bool settings) {
        if(id==16 || id==18 || id==19 || id==6 || id==7 || id==11)return true;
        return settings==(id==17 || (id>=8 && id<=10) || id>=20);
    }
    public static void Layout(Graphics g,bool path,bool busy,bool error,string message,int progress,int tick,bool settings=false,bool shadow=true,string summary="1080p   /   DLSS ×2   /   87,5 %   /   Lecture adaptative") {
        Quality(g);
        Fill(g,Bg,0,144,W,H-144);
        var title=shadow?"Shadow PC Power":"Profil personnalisé";
        if(settings){
            Box(g,C(0x15272d),C(0x375661),30,204,654,76,10);
            Label(g,title,48,212,325,30,18,Mint,true);
            Label(g,"1080p, DLSS ×2 et lectures adaptatives",48,242,331,25,14,Note);
            for(int i=0;i<6;i++) {
                var rect=Buttons[20+i];
                Label(g,Names[20+i],rect.X,rect.Y-34,rect.Width,32,15,Text,true);
            }
            Label(g,"Les budgets mémoire sont plafonnés selon la RAM libre au lancement.",30,531,654,25,13,Note);
            Line(g,Stroke,30,605,684,605);
            Label(g,"Réduit les performances. Diagnostic uniquement.",281,617,402,33,13,C(0xffc399));
            Label(g,message,30,655,654,36,14,error?C(0xff9385):Note);
            Line(g,C(0x293141),30,755,684,755);
            return;
        }
        Label(g,"Dossier du jeu",30,197,430,31,16,Text,true);
        Box(g,C(0x171d28),Stroke,30,233,518,45,8);
        if (!path)Label(g,"Choisir le dossier contenant MicrosoftGame.config",44,233,493,45,14,Dim);
        Label(g,"Génération d’images",30,286,460,34,16,Text,true);
        Label(g,"Affichage",30,443,351,32,16,Text,true);
        Label(g,"Mod solo",472,443,210,32,16,Text,true);
        Label(g,"F9   Performances Larp     /     F4   Caméra Menyoo",30,521,433,24,13,Note);
        Label(g,"Pour une seule partie",472,521,211,24,13,Note);
        Box(g,C(0x15272d),C(0x375661),30,559,654,73,9);
        Label(g,title,48,565,370,28,16,Mint,true);
        Label(g,"Modifiable dans Réglages",460,565,217,28,13,Note);
        Label(g,summary,48,594,618,29,14,Text);
        if (busy) {
            Fill(g,Stroke,30,644,654,3);
            int start=progress<0?(int)(256*(1+Math.Sin(tick/14.0))):0;
            Fill(g,Mint,30+start,644,progress<0?142:6.54f*progress,3);
        }
        var color=error?C(0xff9385):busy?Mint:Note;
        using (var br=new SolidBrush(color))g.FillEllipse(br,31,732,7,7);
        Label(g,message,48,715,635,39,14,color);
        Line(g,C(0x293141),30,755,684,755);
    }
    public static void Button(Graphics g,int id,bool hover,bool focus,bool enabled,int mode,bool compat,bool busy,bool check=false,int choice=0) {
        Quality(g);
        float w=Buttons[id].Width,h=Buttons[id].Height;
        var fg=enabled?Text:Dim; var elevated=hover&&enabled?C(0x283344):Panel;
        if(id==17 || id==26) {
            var color=enabled?(hover?C(0xa6fff0):Mint):Dim;
            Box(g,color,color,1,1,w-2,h-2,9);
            Label(g,Names[id],0,0,w,h,15,Deep,true,true);
        } else if(id>=20) {
            Box(g,elevated,hover?Mint:Stroke,1,1,w-2,h-2,8);
            Label(g,Choices[id-20][choice],14,0,w-55,h,15,fg);
            Line(g,Mint,w-29,17,w-23,23,2);Line(g,Mint,w-23,23,w-17,17,2);
        } else if(id==1||id==2) {
            bool yes=mode==id+1;
            Box(g,yes?C(0x173333):elevated,yes?Mint:Stroke,1,1,w-2,h-2,10);
            using(var p=new Pen(yes?Mint:Dim,1.6f))g.DrawEllipse(p,17,26,16,16);
            if(yes)using(var b=new SolidBrush(Mint))g.FillEllipse(b,21,30,8,8);
            Label(g,Names[id],47,7,w-58,30,19,yes?Mint:fg,true);
            Label(g,id==1?"Recommandé":"Expérimental",47,33,w-58,28,14,Note);
        } else if (id==3) {
            Box(g,compat?Mint:Panel,compat?Mint:Stroke,1,6,18,18,4);
            if(compat){ Line(g,Deep,5,15,9,19,2);Line(g,Deep,9,19,15,11,2); }
            Label(g,"Compatibilité avec MFG Unlocker (module tiers)",30,0,w-32,h,14,hover&&enabled?Mint:fg);
        } else if(id==12 || id==13 || id==18 || id==19){
            Box(g,check?C(0x173333):elevated,check?Mint:Stroke,1,1,w-2,h-2,8);
            Label(g,Names[id],0,0,w,h,15,check?Mint:fg,true,true);
        } else if(id==16){
            Box(g,hover&&enabled?C(0x23504b):C(0x172b30),hover&&enabled?Mint:C(0x375661),1,1,w-2,h-2,8);
            var col=enabled?Mint:Dim;
            using(var pen=new Pen(col,1.65f))g.DrawArc(pen,15,11,14,14,-30,300);
            Line(g,col,20,8,24,11,1.6f);Line(g,col,24,11,20,15,1.6f);
            Label(g,Names[id],38,0,w-46,h,14,col,true,true);
        } else if((id>=8 && id<=10)||id==14||id==15){
            Box(g,check?Mint:Panel,check?Mint:Stroke,1,7,18,18,4);
            if(check){Line(g,Deep,5,16,9,20,2);Line(g,Deep,9,20,15,12,2);}
            Label(g,Names[id],28,0,w-28,h,14,hover&&enabled?Mint:fg);
        } else if(id==11) {
            Label(g,Names[id],0,0,w,h,14,hover&&enabled?Mint:enabled?Note:Dim,false,true);
        } else if(id>=6){
            var c=hover&&enabled?Mint:enabled?Note:Dim;
            if(id==6) {
                using(var p=new Pen(c,1.5f)){g.DrawRectangle(p,5,13,16,11);g.DrawLine(p,6,11,12,11);}
                Label(g,Names[id],30,0,w-30,h,14,c);
            } else {
                Line(g,c,38,10,38,21,1.5f);Line(g,c,33,16,38,21,1.5f);Line(g,c,38,21,43,16,1.5f);Line(g,c,30,25,46,25,1.5f);
                Label(g,Names[id],54,0,w-54,h,14,c,false,true);
            }
        } else {
            var fill=id==5&&enabled?(hover?C(0xa6fff0):Mint):elevated;
            Box(g,fill,id==5&&enabled?fill:Stroke,1,1,w-2,h-2,9);
            if (id==5 && enabled) {
                Poly(g,Deep,new PointF(121,18),new PointF(121,33),new PointF(133,25.5f));
                Label(g,"Jouer en ×"+mode,19,0,w-19,h,18,Deep,true,true);
            } else Label(g,id==5&&busy?"En cours…":Names[id],0,0,w,h,15,fg,true,true);
        }
        if(focus)using(var p=new Pen(Text,1){DashStyle=DashStyle.Dot})g.DrawRectangle(p,4,4,w-8,h-8);
    }
}
}
