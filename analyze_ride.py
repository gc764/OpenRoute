from pathlib import Path
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
ROOT=Path(__file__).resolve().parent
DATA=ROOT/'data'; FIG=ROOT/'figures'; FIG.mkdir(exist_ok=True)
f=pd.read_csv(DATA/'busch_to_college_raw.csv'); t=f.elapsed_ms/1000; mins=t/60; dt=t.diff(); n=len(f)
f['elapsed_s']=t; f['sample_interval_s']=dt; f['altitude_change_from_start_m']=f.altitude_m-f.altitude_m.iloc[0]; f.to_csv(DATA/'busch_to_college_processed.csv',index=False)
metrics=[('Observations',n,'samples'),('Elapsed time',t.iloc[-1],'s'),('Recorded distance',f.distance_mi.iloc[-1],'mi'),('Overall average speed',f.distance_mi.iloc[-1]*3600/t.iloc[-1],'mph'),('Mean sampled speed',f.speed_mph.mean(),'mph'),('Maximum sampled speed',f.speed_mph.max(),'mph'),('Mean reported accuracy',f.accuracy_m.mean(),'m'),('Median reported accuracy',f.accuracy_m.median(),'m'),('Minimum reported accuracy',f.accuracy_m.min(),'m'),('Maximum reported accuracy',f.accuracy_m.max(),'m'),('Reported accuracy <= 10 m',100*(f.accuracy_m<=10).mean(),'%'),('Mean sampling interval',dt.mean(),'s'),('Maximum sampling interval',dt.max(),'s'),('Effective sampling frequency',(n-1)/t.iloc[-1],'Hz'),('Connected observations',int(f.ble_connected.sum()),'samples'),('BLE connected sample fraction',100*f.ble_connected.mean(),'%'),('Missing cells',int(f.iloc[:,:9].isna().sum().sum()),'cells'),('Minimum reported altitude',f.altitude_m.min(),'m'),('Maximum reported altitude',f.altitude_m.max(),'m')]
pd.DataFrame(metrics,columns=['metric','value','unit']).to_csv(DATA/'ride_summary.csv',index=False)
plt.rcParams.update({'font.size':9,'axes.labelsize':9,'axes.titlesize':10,'legend.fontsize':8,'figure.dpi':150,'savefig.bbox':'tight','pdf.fonttype':42,'axes.spines.top':False,'axes.spines.right':False})
def save(fig,name):
 fig.savefig(FIG/(name+'.pdf'));fig.savefig(FIG/(name+'.png'),dpi=300);plt.close(fig)
def finish(ax,xlabel=True):
 ax.grid(True,alpha=.22);ax.set_xlim(0,mins.iloc[-1]);
 if xlabel: ax.set_xlabel('Elapsed time (min)')
fig,ax=plt.subplots(2,1,figsize=(4.2,3.7),sharex=True,layout='constrained');ax[0].plot(mins,f.speed_mph,lw=1);ax[0].axhline(metrics[3][1],ls='--',lw=.8,label='Overall average: 8.37 mph');ax[0].set_ylabel('Speed (mph)');ax[0].legend(loc='upper right');ax[0].set_ylim(0,21);finish(ax[0],False);ax[1].plot(mins,f.distance_mi,lw=1.3);ax[1].set_ylabel('Distance (mi)');finish(ax[1]);save(fig,'ride_performance')
fig,ax=plt.subplots(2,1,figsize=(4.2,3.65),sharex=True,layout='constrained');ax[0].plot(mins,f.accuracy_m,lw=1);ax[0].axhline(f.accuracy_m.mean(),ls='--',lw=.8,label='Mean: 6.64 m');ax[0].set_ylabel('Reported accuracy (m)');ax[0].set_ylim(0,11);ax[0].legend(loc='lower right');finish(ax[0],False);ax[1].plot(mins,dt,lw=.7);ax[1].axhline(dt.mean(),ls='--',lw=.8,label='Mean: 1.15 s');ax[1].set_ylabel('Sample interval (s)');ax[1].set_ylim(0,2.7);ax[1].legend(loc='upper right');finish(ax[1]);save(fig,'ride_quality')
# Local equirectangular projection.
lat0=f.latitude.iloc[0];lon0=f.longitude.iloc[0];x=(f.longitude-lon0)*111.32*np.cos(np.deg2rad(lat0)); y=(f.latitude-lat0)*111.32
fig,ax=plt.subplots(figsize=(3.8,4.6),layout='constrained');ax.plot(x,y,lw=1.5,label='Recorded trajectory');ax.scatter([x.iloc[0],x.iloc[-1]],[y.iloc[0],y.iloc[-1]],marker='o',s=35,zorder=3);ax.annotate('Start: Busch',(x.iloc[0],y.iloc[0]),xytext=(10,-8),textcoords='offset points');ax.annotate('End: College Ave.',(x.iloc[-1],y.iloc[-1]),xytext=(9,-14),textcoords='offset points');ax.set_aspect('equal');ax.set_xlabel('East displacement (km)');ax.set_ylabel('North displacement (km)');ax.grid(alpha=.25);ax.margins(.18);save(fig,'ride_trajectory')
fig,ax=plt.subplots(figsize=(4.2,2.2),layout='constrained');ax.plot(mins,f.altitude_m,lw=1);ax.set_ylabel('Reported altitude (m)');finish(ax);save(fig,'ride_altitude_unverified')
fig,ax=plt.subplots(figsize=(4.2,2.1),layout='constrained');ax.step(mins,f.ble_connected.astype(int),where='post');ax.set_yticks([0,1],['Disconnected','Connected']);ax.set_ylim(-.2,1.2);finish(ax);save(fig,'ride_ble_status')
# System architecture.
fig,ax=plt.subplots(figsize=(7.0,2.15),layout='constrained');ax.set_xlim(0,10);ax.set_ylim(0,3);ax.axis('off')
def box(x,y,w,h,s,style='solid'):
 ax.add_patch(FancyBboxPatch((x,y),w,h,boxstyle='round,pad=0.07',facecolor='white',edgecolor='black',linestyle=style,linewidth=1));ax.text(x+w/2,y+h/2,s,ha='center',va='center',fontsize=9)
def arrow(a,b,s='',bi=False):
 ax.annotate('',xy=b,xytext=a,arrowprops={'arrowstyle':'<->' if bi else '->','lw':1});
 if s:ax.text((a[0]+b[0])/2,(a[1]+b[1])/2+.15,s,ha='center',va='bottom',fontsize=8)
box(.15,1.95,2.1,.75,'Phone GPS\nLocation samples');box(3.05,1.6,3.1,1.1,'Flutter Android app\nRide metrics / controls\nLocal ride log / CSV');box(7.5,1.6,2.25,1.1,'LilyGO ESP32-S3\nAMOLED display\nRide timer');box(3.05,.12,3.1,.67,'OpenStreetMap / BRouter\nRoute planning');box(7.5,.12,2.25,.67,'External GNSS / SD\nStandalone logging','dashed');arrow((2.25,2.32),(3.05,2.32));arrow((6.15,2.15),(7.5,2.15),'BLE',True);arrow((4.6,.79),(4.6,1.6),'',True);ax.text(8.62,1.13,'Not field-validated',ha='center',fontsize=8);save(fig,'final_architecture')
