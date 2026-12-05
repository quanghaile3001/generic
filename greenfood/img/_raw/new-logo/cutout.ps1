param([string]$In, [string]$Out, [int]$Scale = 2)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Collections.Generic;
public static class Cutout {
  public static List<string> Sizes = new List<string>(); public static int MinHole = 120;
  public static Bitmap Run(Bitmap src, int bgMin, int band) {
    int w = src.Width, h = src.Height;
    var px = new int[w*h];
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) px[y*w+x] = src.GetPixel(x,y).ToArgb();
    Func<int,bool> nearWhite = c => { int r=(c>>16)&255, g=(c>>8)&255, b=c&255; int mn=Math.Min(r,Math.Min(g,b)), mx=Math.Max(r,Math.Max(g,b)); return mn>=bgMin && mx-mn<=25; };
    // 1) background = near-white pixels connected to the image border
    var bg = new bool[w*h]; var q = new Queue<int>();
    for (int x=0;x<w;x++){ foreach (int y in new[]{0,h-1}) { int i=y*w+x; if(!bg[i]&&nearWhite(px[i])){bg[i]=true;q.Enqueue(i);} } }
    for (int y=0;y<h;y++){ foreach (int x in new[]{0,w-1}) { int i=y*w+x; if(!bg[i]&&nearWhite(px[i])){bg[i]=true;q.Enqueue(i);} } }
    while(q.Count>0){ int i=q.Dequeue(), x=i%w, y=i/w;
      foreach (var d in new[]{-1,1,-w,w}) { int j=i+d; if(j<0||j>=w*h) continue; if((d==-1&&x==0)||(d==1&&x==w-1)) continue;
        if(!bg[j]&&nearWhite(px[j])){bg[j]=true;q.Enqueue(j);} } }
    // 1b) enclosed near-white regions (letter counters of O/O/D) are background too when large;
    //      small ones (sparkles on the clovers) are kept
    var seen = new bool[w*h]; Sizes.Clear();
    for (int s=0;s<w*h;s++){ if(bg[s]||seen[s]||!nearWhite(px[s])) continue;
      var comp = new List<int>(); var cq = new Queue<int>(); cq.Enqueue(s); seen[s]=true;
      while(cq.Count>0){ int i=cq.Dequeue(), x=i%w; comp.Add(i);
        foreach (var d in new[]{-1,1,-w,w}) { int j=i+d; if(j<0||j>=w*h) continue; if((d==-1&&x==0)||(d==1&&x==w-1)) continue;
          if(!seen[j]&&!bg[j]&&nearWhite(px[j])){seen[j]=true;cq.Enqueue(j);} } }
      int cx=0, cy=0; foreach(int i in comp){cx+=i%w;cy+=i/w;}
      Sizes.Add(comp.Count+"@"+(cx/comp.Count)+","+(cy/comp.Count));
      if (comp.Count >= MinHole) foreach(int i in comp) bg[i]=true;
    }
    // 2) distance (in px) from background, for an edge band
    var dist = new int[w*h]; for(int i=0;i<w*h;i++) dist[i]= bg[i]?0:int.MaxValue;
    var q2 = new Queue<int>(); for(int i=0;i<w*h;i++) if(bg[i]) q2.Enqueue(i);
    while(q2.Count>0){ int i=q2.Dequeue(), x=i%w; foreach (var d in new[]{-1,1,-w,w,-w-1,-w+1,w-1,w+1}) { int j=i+d; if(j<0||j>=w*h) continue; int xj=j%w; if(Math.Abs(xj-x)>1) continue; if(dist[j]>dist[i]+1){dist[j]=dist[i]+1;q2.Enqueue(j);} } }
    var outB = new Bitmap(w,h,PixelFormat.Format32bppArgb);
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) { int i=y*w+x, c=px[i]; int r=(c>>16)&255,g=(c>>8)&255,b=c&255;
      if (bg[i]) { outB.SetPixel(x,y,Color.FromArgb(0,255,255,255)); continue; }
      if (dist[i] <= band) {
        // colour-to-alpha against white (unblend anti-aliased edge)
        double a = Math.Max((255-r)/255.0, Math.Max((255-g)/255.0, (255-b)/255.0));
        if (a < 0.02) { outB.SetPixel(x,y,Color.FromArgb(0,255,255,255)); continue; }
        a = Math.Min(1.0, a / 0.85); // keep solid strokes fully opaque
        Func<int,int> un = v => Math.Max(0, Math.Min(255, (int)Math.Round((v - 255*(1-a))/a)));
        outB.SetPixel(x,y,Color.FromArgb((int)Math.Round(a*255), un(r), un(g), un(b)));
      } else outB.SetPixel(x,y,Color.FromArgb(255,r,g,b));
    }
    return outB;
  }
}
"@
$src = New-Object System.Drawing.Bitmap $In
$cut = [Cutout]::Run($src, 205, 3)
"enclosed white regions (size@x,y): " + ([Cutout]::Sizes -join "  ")
# crop to visible bounds
$minX=$cut.Width;$minY=$cut.Height;$maxX=0;$maxY=0
for($y=0;$y -lt $cut.Height;$y++){for($x=0;$x -lt $cut.Width;$x++){ if($cut.GetPixel($x,$y).A -gt 8){ if($x-lt$minX){$minX=$x};if($y-lt$minY){$minY=$y};if($x-gt$maxX){$maxX=$x};if($y-gt$maxY){$maxY=$y} } }}
$pad=4; $rect = New-Object System.Drawing.Rectangle ([Math]::Max(0,$minX-$pad)), ([Math]::Max(0,$minY-$pad)), ([Math]::Min($cut.Width,$maxX+$pad+1)-[Math]::Max(0,$minX-$pad)), ([Math]::Min($cut.Height,$maxY+$pad+1)-[Math]::Max(0,$minY-$pad))
$crop = $cut.Clone($rect, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
# upscale for sharper display (logo source is small)
$big = New-Object System.Drawing.Bitmap ($crop.Width*$Scale), ($crop.Height*$Scale), ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g=[System.Drawing.Graphics]::FromImage($big); $g.InterpolationMode='HighQualityBicubic'; $g.PixelOffsetMode='HighQuality'; $g.CompositingMode='SourceCopy'
$g.DrawImage($crop, 0, 0, $big.Width, $big.Height); $g.Dispose()
$big.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"{0}x{1} -> {2}" -f $big.Width, $big.Height, $Out
