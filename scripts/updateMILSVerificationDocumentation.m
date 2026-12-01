function updateMILSVerificationDocumentation()
%UPDATEMODELDOCUMENTATION Synchronize draft requirements and in-model comments.
% Reads the editable requirement catalog. Keeps requirement IDs, existing links,
% block IDs, topology and user-arranged block positions. Updates only our notes.
root=fileparts(fileparts(mfilename('fullpath')));
catalog=jsondecode(fileread(fullfile(root,'requirements','mils-verification-details.json')));
models={'SatelliteMILS','SatelliteGNC','MagnetorquerControl'};
for k=1:numel(models), open_system(models{k}); end
arch=systemcomposer.openModel('SatelliteArchitecture');
busArch=systemcomposer.openModel('SatelliteBusArchitecture');
rs=slreq.load(fullfile(root,'requirements','SatelliteMILSVerification.slreqx'));
for k=1:numel(catalog)
    item=catalog(k);
    req=find(rs,'Type','Requirement','Id',item.Id);
    isNew=isempty(req);
    if isNew, req=add(rs,'Id',item.Id,'Summary',item.Summary); end
    req.Summary=item.Summary;
    req.Description=sprintf('%s\n\n検証条件: %s\n\n割当: %s / %s\n状態: Draft / 更新: 2026-11-19', ...
        item.Description,item.Verification,item.Component,item.ImplementationSID);
    req.Description=strrep(req.Description,'2026-11-19','2026-11-30');
    req.Rationale=item.Rationale;
    req.Keywords={'draft',lower(item.Group)};
    if isNew
        slreq.createLink(Simulink.ID.getHandle(item.ImplementationSID),req);
        component=resolveComponent(arch.Architecture,item.Component);
        slreq.createLink(component,req);
    elseif strcmp(item.Group,'Power') || strcmp(item.Group,'Bus') || strcmp(item.Group,'Thermal')
        % Update explicit EPS allocations after a subsystem is moved or
        % replaced. Preserve requirement IDs and links to the full bus model.
        component=resolveComponent(arch.Architecture,item.Component);
        ensureAllocation(req,Simulink.ID.getHandle(item.ImplementationSID),'SatelliteMILS');
        ensureAllocation(req,component.SimulinkHandle,'SatelliteArchitecture');
    end
end

busCatalog=jsondecode(fileread(fullfile(root,'requirements','power-bus-traceability.json')));
for k=1:numel(busCatalog)
    req=find(rs,'Type','Requirement','Id',busCatalog(k).Id);
    for j=1:numel(busCatalog(k).BusComponents)
        path=busCatalog(k).BusComponents{j};
        component=resolveComponent(busArch.Architecture,path);
        marker=['SatelliteBus allocation: ' busCatalog(k).Id ' / ' path];
        existing=inLinks(req);
        if isempty(existing) || ~any(strcmp({existing.Description},marker))
            link=slreq.createLink(component,req);
            link.Type='Implement';
            link.Description=marker;
        end
    end
end
busDocumentCatalog=catalog([]);
for k=1:numel(busCatalog)
    item=catalog(strcmp({catalog.Id},busCatalog(k).Id));
    for j=1:numel(busCatalog(k).BusComponents)
        item.Component=busCatalog(k).BusComponents{j};
        busDocumentCatalog(end+1)=item; %#ok<AGROW>
    end
end
save(rs);
linkSets=slreq.find('Type','LinkSet');
for k=1:numel(linkSets), save(linkSets(k)); end
% Functional descriptions for helper subsystems supplement the allocated reqs.
helpers={
'ReactionWheels','mode 3: 直交3軸ロータ角運動量h[N m s]を0.02秒周期で更新。hNext=h-step*tau_rw。容量を超える方向の駆動を制限し、機体反作用には-omega cross hを含む。速度rpm・角運動量・反作用トルク・飽和をログ。';
'MomentumBalance','実現可能な反作用トルクを制限してからロータ角運動量を更新する。状態の切捨てを行わない。mode 0/1/2では従来の直接トルク近似へバイパスする。';
'GPSToICRFCoordinates','GPSのLLA[deg,deg,m]とNED速度[m/s]をECEF経由でICRF位置速度に戻す。速度の地球自転項と真位置の局所NED基底を使用する。';
'ICRFToGPSCoordinates','真値ICRF位置速度からGPS入力LLA/NEDへ変換する。共通Julian epochで地球回転を評価し、ECEF速度変換に自転項を含める。';
'ECEFToNED','測地緯度・経度から右手系NED基底を構成する。ベクトル成分のみを回転し、大きさ・単位を維持する。';
'AvailabilityAndTiming','取得時刻の測定可否と配送時刻を分離する。updateは新規有効フレームのみ、validは配送された有効性、ageは最終取得からの経過秒。';
'DeliveryAndAge','cfg.Tsでtickを計算し、trackerLatency後のtrackerPeriod周期でfreshを生成する。初回配送前age=-1、受信後age=time-acquisition。';
'MeasurementValidity','trackerEnabled、|omega|がtrackerMaxRate以下、指定欠測区間の外、の全条件で取得を有効にする。区間は開始を含み終了を含まない。';
'QuaternionMeasurement','真のq_BIへ3軸角度雑音と取付バイアスの回転を乗算し、単位Quaternionとして配送遅延経路へ渡す。';
'AngularErrorToQuaternion','3軸回転ベクトル[rad]をスカラー先頭Quaternionへ変換する。角度が1e-12未満では小角近似[1;rotation/2]を用いて正規化する。';
'AttitudeMeasurement','真姿勢と角度誤差Quaternionを順序を保って乗算する。qと-qは同一姿勢であり成分差をそのまま角度誤差と解釈しない。';
'NormalizeMeasurement','測定Quaternionを正規化して姿勢インターフェースに供給する。出力ノルム誤差の検証条件は1e-10。';
'ThreeAxisActuation','機体系X/Y/Zの直接トルク指令を同一パラメーターの独立二次アクチュエータへ分配して結合する。単位N m。';
'XAxisActuator','X軸の二次応答。固有角周波数10 rad/s、減衰0.8、振幅0.01 N m、変化率0.02 N m/s。';
'YAxisActuator','Y軸の二次応答。固有角周波数10 rad/s、減衰0.8、振幅0.01 N m、変化率0.02 N m/s。';
'ZAxisActuator','Z軸の二次応答。固有角周波数10 rad/s、減衰0.8、振幅0.01 N m、変化率0.02 N m/s。';
'MagneticTorque_mCrossB','実際の磁気モーメントm[A m^2]と機体系磁場B[T]の外積をとる。tau=m cross B [N m]はBに直交する。';
'WorldMagneticModel','指定decimal yearと測地位置からNED地磁場を求める標準WMM。出力nTを後段でTeslaへ変換する。';
'ThreeAxisGyroscope','標準Three-axis Gyroscopeにより角速度の帯域と雑音をモデル化する。自由落下重心条件のg感度入力はゼロ。';
'QuaternionError','目標の逆Quaternionと推定Quaternionの積から姿勢差を求める。後段でスカラー部の符号をそろえて最短回転を選択する。';
'ReferenceInverse','単位の目標Quaternionの共役[q0;-qv]を計算する。Quaternion規約はスカラー先頭・ICRF→Body。';
'ShortestArcError','qと-qの等価性を用い、q0が負なら誤差Quaternionを反転する。制御誤差ベクトル=-2*qv、誤差角=2*atan2(norm(qv),abs(q0))*180/pi [deg]。';
'ThreeAxisRatePI','各軸のレート誤差にPIを適用する。P=cfg.rateP、I=cfg.rateI、内部出力制限±cfg.torqueMax、clampingで積分飽和を抑える。';
'LVLHFrame','基準位置速度からZ=-rhat、Y=-hhat、X=Y cross Zを構成する。omega_I=cross(r,v)/dot(r,r)をフィードフォワードする。';
'OrbitEKF','ICRF位置速度6状態を二体RK4で予測しGNSS測定で補正する。cfg.navQ/navR/navP0、初期cfg.r0/v0を使用する。';
};
for modelIndex=1:numel(models)
    model=models{modelIndex};
    blocks=find_system(model,'LookUnderMasks','all','FollowLinks','off','Type','Block');
    for k=1:numel(blocks)
        block=blocks{k}; sid=Simulink.ID.getSID(block);
        own=find(strcmp({catalog.ImplementationSID},sid));
        if isempty(own)
            % Inherit the nearest allocated ancestor for helper explanations.
            parent=get_param(block,'Parent');
            while ~isempty(parent) && ~strcmp(parent,model)
                own=find(strcmp({catalog.ImplementationSID},Simulink.ID.getSID(parent)));
                if ~isempty(own), break; end
                parent=get_param(parent,'Parent');
            end
        end
        type=get_param(block,'BlockType');
        name=get_param(block,'Name');
        helper=find(strcmp(helpers(:,1),name),1);
        if isempty(own) && isempty(helper), continue; end
        if ~strcmp(get_param(block,'LinkStatus'),'none'), continue; end
        if ~any(strcmp(type,{'SubSystem','ModelReference'})) && isempty(find(strcmp({catalog.ImplementationSID},sid),1))
            continue
        end
        details='';
        if ~isempty(helper), details=[helpers{helper,2} newline newline]; end
        for index=own
            details=[details sprintf('%s [%s / Draft]\n%s\n%s\n検証: %s\n\n', ...
                catalog(index).Id,catalog(index).Group,catalog(index).Summary, ...
                catalog(index).Description,catalog(index).Verification)]; %#ok<AGROW>
        end
        % Public Description API fallback: model_edit server cannot attach in
        % this environment. These are documentation-only, no structural edits.
        set_param(block,'Description',mergeDescription(get_param(block,'Description'),details));
        if strcmp(type,'SubSystem') && any(strcmp(get_param(block,'SFBlockType'),{'','NONE'}))
            note=[name newline];
            if ~isempty(helper), note=[note helpers{helper,2} newline]; end %#ok<AGROW>
            for index=own
                note=[note catalog(index).Id ': ' catalog(index).Summary newline]; %#ok<AGROW>
            end
            note=[note '詳細: このサブシステムのBlock Properties > Description / Requirementsリンク']; %#ok<AGROW>
            updateNote(block,note);
        end
    end
    updateNote(model,sprintf(['MILS検証仕様の説明 / Draft 2026-11-30\n' ...
        '各サブシステム内の注釈とBlock Properties > Descriptionに処理・入出力・検証条件を記載。\n' ...
        'MILS検証仕様: SatelliteMILSVerification.slreqx / 閲覧用: docs/requirements-definition.md\n' ...
        'ICRF→Body、スカラー先頭Quaternion、SI単位。GNC/測定0.1 s、プラント0.02 s。\n' ...
        'B2B: ModelB2BApp(''SatelliteMILS'') → Run → MILS → SILS → 全ログ比較。']));
    save_system(model);
end
documentArchitecture(arch.Architecture,catalog,'');
documentArchitecture(busArch.Architecture,busDocumentCatalog,'');
updateNote('SatelliteArchitecture',sprintf(['衛星システム要求定義 / Draft 2026-11-30\n' ...
    'GNC: 軌道航法・地心指向・姿勢制御・SIL実行。Plant: J2軌道姿勢・アクチュエータ・地磁場。\n' ...
    'Sensor: GNSS・ジャイロ・スタートラッカ（遅延/欠測/有効性）。\n' ...
    '各コンポーネントのDescriptionとImplementリンクから要求本文・数値条件・検証基準を参照。\n' ...
    'PowerSystem: 発電・充放電・配電・7系統負荷・集中熱・低SOC保護。35件のDraft要求。\n' ...
    '既定実行100 sと回帰試験300/600 sを区別。二体エネルギー基準はPoint-mass時のみ。\n' ...
    'B2BはSatelliteMILSの参照モードを切替え、34ログ全成分をMILS→SILSで比較する。']));
save_system('SatelliteArchitecture');
save_system('SatelliteBusArchitecture');
trace=struct2table(catalog);
writetable(trace(:,{'Id','Component','ImplementationSID','Status'}), ...
    fullfile(root,'requirements','traceability.csv'));
fprintf('Updated %d draft requirements and model documentation.\n',numel(catalog));
end

function ensureAllocation(req,handle,model)
expected=Simulink.ID.getSID(handle);
expected=expected(numel(model)+1:end);
marker=['Satellite allocated implementation: ' req.Id ' / ' model];
links=inLinks(req);
found=false;
for k=1:numel(links)
    src=source(links(k));
    [~,name,ext]=fileparts(src.artifact);
    if strcmpi([name ext],[model '.slx']) && strcmp(links(k).Type,'Implement')
        if strcmp(src.id,expected)
            found=true;
            if isempty(links(k).Description), links(k).Description=marker; end
        elseif strcmp(links(k).Description,marker)
            % Replace only this helper's previous explicit allocation.
            % Preserve additional implementation links authored by the user.
            links(k).remove();
        end
    end
end
if ~found
    link=slreq.createLink(handle,req);
    link.Description=marker;
end
end

function component=resolveComponent(architecture,path)
parts=strsplit(path,'/');
for k=1:numel(parts)
    component=architecture.getComponent(parts{k});
    architecture=component.Architecture;
end
end

function text=mergeDescription(previous,details)
marker='[MILS verification specifications]';
index=strfind(previous,marker);
if ~isempty(index), previous=strtrim(previous(1:index(1)-1)); end
text=sprintf('%s\n\n%s\n%s',previous,marker,details);
end

function updateNote(scope,text)
notes=find_system(scope,'SearchDepth',1,'FindAll','on','Type','annotation');
tag='SatelliteMILSVerification';
selected=[];
for k=1:numel(notes)
    note=get_param(notes(k),'Object');
    if strcmp(note.Tag,tag), selected=note; break; end
end
if isempty(selected)
    blocks=find_system(scope,'SearchDepth',1,'Type','Block');
    bottom=0;
    for k=1:numel(blocks)
        if strcmp(blocks{k},scope), continue; end
        pos=get_param(blocks{k},'Position'); bottom=max(bottom,pos(4));
    end
    selected=Simulink.Annotation(scope,text);
    selected.Tag=tag;
    selected.Position=[20 bottom+60];
else
    selected.Text=text;
end
selected.Interpreter='off';
end

function documentArchitecture(architecture,catalog,prefix)
for component=architecture.Components
    path=component.Name;
    if ~isempty(prefix), path=[prefix '/' path]; end %#ok<AGROW>
    indices=find(strcmp({catalog.Component},path));
    details='';
    for index=indices
        details=[details sprintf('%s [%s / Draft]\n%s\n%s\n検証: %s\n\n', ...
            catalog(index).Id,catalog(index).Group,catalog(index).Summary, ...
            catalog(index).Description,catalog(index).Verification)]; %#ok<AGROW>
    end
    if ~isempty(details)
        handle=component.SimulinkHandle;
        set_param(handle,'Description',mergeDescription(get_param(handle,'Description'),details));
        if ~component.isReference
            updateNote(getfullname(handle),[path newline details]);
        end
    end
    if ~component.isReference && ~isempty(component.Architecture.Components)
        documentArchitecture(component.Architecture,catalog,path);
    end
end
end
