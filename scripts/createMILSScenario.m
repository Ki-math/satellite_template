function scene = createMILSScenario(time,state,reference,epochJD,showViewer)
%CREATEMILSSCENARIO Replay actual MILS ephemeris and attitude in satelliteScenario.
% time is seconds from epochJD (UTC Julian date). Position/velocity are
% geocentric ICRF, in m and m/s. q_BI is scalar-first, inertial to body.
if nargin<5
    showViewer=true;
end
time=time(:);
assert(numel(time)>=2 && all(diff(time)>0),'Satellite:ScenarioTime', ...
    'At least two strictly increasing sample times are required.');
assert(isequal(size(state),[numel(time),13]) && ...
    isequal(size(reference),[numel(time),6]),'Satellite:ScenarioSize', ...
    'State and reference must be N-by-13 and N-by-6.');
assert(all(isfinite([time state reference]),'all'),'Satellite:ScenarioFinite', ...
    'Scenario samples must be finite.');
q=state(:,7:10);
qnorm=vecnorm(q,2,2);
assert(all(qnorm>1e-12),'Satellite:ScenarioQuaternion','Invalid quaternion.');
q=q./qnorm;
% Keep equivalent quaternion samples on the same hemisphere for interpolation.
for k=2:size(q,1)
    if dot(q(k,:),q(k-1,:))<0
        q(k,:)=-q(k,:);
    end
end
epoch=datetime(epochJD,'ConvertFrom','juliandate','TimeZone','UTC');
dates=epoch+seconds(time);
sc=satelliteScenario(dates(1),dates(end),median(diff(time)));
sc.AutoShow=false;
sat=satellite(sc,timetable(dates,state(:,1:3)), ...
    timetable(dates,state(:,4:6)),'CoordinateFrame','inertial', ...
    'Name','MILS Spacecraft','Visual3DModel','SmallSat.glb', ...
    'Visual3DModelScale',20000); % Display scale only; ephemeris stays in meters.
pointAt(sat,timetable(dates,q),'CoordinateFrame','inertial','Format','quaternion');
ref=satellite(sc,timetable(dates,reference(:,1:3)), ...
    timetable(dates,reference(:,4:6)),'CoordinateFrame','inertial', ...
    'Name','Kepler Reference');
ref.ShowLabel=false;
ref.MarkerColor=[0.95 0.55 0.1];
scene=struct('Scenario',sc,'Spacecraft',sat,'Reference',ref,'Viewer',[], ...
    'Time',time,'QuaternionBI',q);
if showViewer
    viewer=satelliteScenarioViewer(sc,'Name','Satellite MILS - Orbit and Attitude', ...
        'Basemap','darkwater','PlaybackSpeedMultiplier',20);
    groundTrack(sat,'Viewer',viewer);
    coordinateAxes(sat,'Viewer',viewer,'Scale',2);
    camtarget(viewer,sat);
    scene.Viewer=viewer;
    play(sc);
end
end
