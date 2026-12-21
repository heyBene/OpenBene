using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
public class Route{
const int S=8,W=66*S,H=88*S,N=W*H;
static double[] widths={.2,.26,.42,.56,.8,1.2,.62};
static int[][] map=widths.Select(w=>new int[N*2]).ToArray();
static int[] cost=new int[N*2],prev=new int[N*2];
static int X(int p)=>p%W;
static int Y(int p)=>p%N/W;
static int at(double x,double y,int z)=>(int)Math.Round(x*S)+W*(int)Math.Round(y*S)+z*N;
static void block(double x,double y,double w,double h,int z,int net,bool pad=false){
for(int t=0;t<widths.Length;t++){
 var m=map[t];bool via=t==6;
 double r=widths[t]/2+.215;
 int a=via||z==2?0:z,b=via?0:z==2?1:z;
 for(int i=Math.Max(0,(int)((x-w-r)*S));i<=Math.Min(W-1,(x+w+r)*S);i++){
 double dx=Math.Max(0,Math.Abs(x-i/(double)S)-w);
 for(int j=Math.Max(0,(int)((y-h-r)*S));j<=Math.Min(H-1,(y+h+r)*S);j++){
 double dy=Math.Max(0,Math.Abs(y-j/(double)S)-h);
 if(dx*dx+dy*dy>=r*r)continue;
 for(int l=a;l<=b;l++){int p=i+j*W+l*N;
 m[p]=(via&&pad||m[p]!=0&&m[p]!=net)?-1:net;}
}}}}
class Pad{
public string id,n; public int p,z,k;
public Pad(string s){
var a=s.Split(' ');id=a[0]+"."+a[1];n=a[2];z=int.Parse(a[7]);double x=double.Parse(a[3]),y=double.Parse(a[4]);
p=at(x,y,z%2);if(!ids.ContainsKey(n))ids[n]=ids.Count+1;k=ids[n];
double extra=id.StartsWith("H")?1.35:0;
block(x,y,double.Parse(a[5])/2+extra,double.Parse(a[6])/2+extra,z,k,true);
}}
static Dictionary<string,int> ids=new Dictionary<string,int>();
static int dist(int a,int b){int x=Math.Abs(X(a)-X(b)),y=Math.Abs(Y(a)-Y(b));return 10*Math.Max(x,y)+4*Math.Min(x,y);}
static StreamWriter file;
static int[] ds={1,-1,W,-W,W+1,W-1,-W+1,-W-1};
static bool path(Pad a,Pad b,int t){
var m=map[t];int k=a.k;bool plane=b==null;int end=plane?a.p:b.p;
Array.Fill(cost,int.MaxValue);
var q=new PriorityQueue<int,int>();
for(int z=0;z<2;z++)if(a.z==2||a.z==z){
 int i=a.p%N+z*N;if(m[i]!=0&&m[i]!=k)continue;
 cost[i]=0;prev[i]=-1;q.Enqueue(i,0);}
int last=-1;
while(q.Count>0){
 int i=q.Dequeue();if(cost[i]<0)continue;
 int d=cost[i];cost[i]=-1;
 bool can=map[6][i%N]==0||map[6][i%N]==k;
 if(plane?can:i==end||b.z==2&&i%N==end%N){last=i;break;}
 if(plane&&d>95*S)continue;
 for(int j=0;j<9;j++){
 bool via=j==8;if(via&&(!can||plane))continue;
 int u=via?(i+N)%(N*2):i+ds[j];
 if(X(u)<7||Y(u)<7||X(u)>W-7||Y(u)>H-7||cost[u]<0||m[u]!=0&&m[u]!=k)continue;
 int c=d+(via?320:(j<4?10:14)+(prev[i]>=0&&i-prev[i]!=u-i?28:0));
 if(c>=cost[u])continue;
 prev[u]=i;cost[u]=c;q.Enqueue(u,c+(plane?0:dist(u,end)));
 }}
if(last<0)return false;
int tail=last;
if(plane)viaAt(last,a.n,k);
for(int i=last;i>=0;i=prev[i]){
 int u=prev[i];
 double r=widths[t]/2;
 block(X(i)/(double)S,Y(i)/(double)S,r,r,i/N,k);
 if(u<0||i-u!=tail-i&&tail!=i&&prev[tail]-tail!=u-i){
 if(tail!=i)line(a.n,tail,i,t);tail=i;}
 if(u>=0&&u/N!=i/N){viaAt(i,a.n,k);tail=u;}
}
return true;}
static void viaAt(int i,string n,int k){
 block(X(i)/(double)S,Y(i)/(double)S,.31,.31,2,k,true);
 file.WriteLine(n+" V "+X(i)+" "+Y(i));}
static void line(string n,int a,int b,int t){
 file.WriteLine(n+" "+a/N+" "+X(a)+" "+Y(a)+" "+X(b)+" "+Y(b)+" "+widths[t]);}

public static void Run(){
file=new StreamWriter("routes");
var pads=File.ReadLines("pads").Select(s=>new Pad(s)).Where(p=>p.n!="_").ToList();
foreach(int x in new[]{9,31})foreach(int dx in new[]{-5,5})foreach(int dy in new[]{-18,18})viaAt(at(x,52,0)+dx+dy*W,"GND",ids["GND"]);
var jobs=new List<(Pad a,Pad b,int width,int rank)>();
foreach(var g in pads.GroupBy(a=>a.n)){
 string n=g.Key;
 if(n=="GND"||n=="VBAT"){
 foreach(var p in g.Where(p=>p.z!=2&&!p.id.StartsWith("U4.41")).GroupBy(p=>p.id.StartsWith("U6.9")||p.id.StartsWith("U7.9")?p.id:p.p.ToString()).Select(h=>h.First()))
 jobs.Add((p,null,p.id.StartsWith("U4")||p.id.StartsWith("J4")?1:3,65));
 continue;}
 var pool=g.OrderBy(p=>p.id.StartsWith("L")?-1:p.id=="J4.A9"?0:p.id=="J4.A4"?1:2).ToList();var tree=new List<Pad>{pool[0]};pool.RemoveAt(0);
 while(pool.Count>0){
 var e=(from x in tree from y in pool orderby ((x.id.StartsWith("R2")||y.id.StartsWith("R2"))&&(n=="P3V3"||n=="M12V"||n=="SERVO7")?100000+dist(x.p,y.p):n=="USB5"&&y.id=="J4.A4"?0:dist(x.p,y.p)) select (a:x,b:y)).First();
 tree.Add(e.b);pool.Remove(e.b);
 int t=n.StartsWith("SWU")||n.EndsWith("ISEN")?3:n.StartsWith("BAT")?5:n=="M12V"||n=="SERVO7"?4:n.EndsWith("_P")||n.EndsWith("_N")&&n.StartsWith("M")||n=="CHG_F"?3:n=="P3V3"?2:0;
 if((e.a.id.StartsWith("R2")||e.b.id.StartsWith("R2"))&&n!="SERVO7")t=0;
 int rank=n.StartsWith("SWU")||n.StartsWith("BTU")||n.EndsWith("ISEN")?1:n.StartsWith("D_")||n.StartsWith("USB_")?2:Math.Min(dist(e.a.p,e.b.p)/8,500)+10;
 if(n=="P3V3"&&t>0)rank=Math.Min(rank,110);if(n=="ML_IN1"||n=="ML_IN2")rank=7; if(n=="ML_P"||n=="MR_P")rank=50;if(n=="USB5")rank=5;if(n.StartsWith("CC"))rank=3;jobs.Add((e.a,e.b,t,rank));}}
foreach(var j in jobs.OrderBy(j=>j.rank)){
 int t=j.width;
 while(t>=0&&!path(j.a,j.b,t))t--;
 if(t<0||t<j.width-1)Console.WriteLine(j.a.n+" "+j.a.id+" "+j.b?.id+" "+t);}
file.Close();}
}
