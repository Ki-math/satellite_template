function output=publishModelGuide()
%PUBLISHMODELGUIDE Render the editable model guide to a math-rich PDF.
root=fileparts(fileparts(mfilename('fullpath')));
source=fullfile(root,'docs','SatelliteMILS_ModelGuide.md');
output=fullfile(root,'docs','SatelliteMILS_ModelGuide_v3.pdf');
lines=splitlines(string(fileread(source)));
rpt=mlreportgen.report.Report(output,'pdf');
rpt.Locale='ja';
open(rpt);
k=1;
equationIndex=0;
while k<=numel(lines)
    line=char(lines(k));
    if isempty(strtrim(line)), k=k+1; continue; end
    if strcmp(strtrim(line),'$$')
        k=k+1; markup='';
        while k<=numel(lines) && ~strcmp(strtrim(lines(k)),'$$')
            markup=[markup char(lines(k))]; %#ok<AGROW>
            k=k+1;
        end
        markup=matlabLatex(markup);
        equationIndex=equationIndex+1;
        equationImage=renderEquation(markup,root,equationIndex);
        equation=mlreportgen.dom.Image(equationImage);
        info=imfinfo(equationImage);
        width=min(6,info.Width/200);
        equation.Width=sprintf('%.3fin',width);
        equation.Height=sprintf('%.3fin',width*info.Height/info.Width);
        append(rpt,equation);
    elseif startsWith(line,'![')
        parts=regexp(line,'^!\[(.*?)\]\((.*?)\)$','tokens','once');
        image=mlreportgen.dom.Image(fullfile(root,'docs',parts{2}));
        info=imfinfo(fullfile(root,'docs',parts{2}));
        width=min(6,5.5*info.Width/info.Height);
        image.Width=sprintf('%.3fin',width);
        image.Height=sprintf('%.3fin',width*info.Height/info.Width);
        append(rpt,image);
        append(rpt,paragraph(parts{1}));
    elseif startsWith(line,'|')
        rows={};
        while k<=numel(lines) && startsWith(lines(k),'|')
            row=char(lines(k));
            cells=strsplit(row,'|'); cells=cells(2:end-1);
            separator=all(cellfun(@(s)~isempty(regexp(strtrim(s),'^[-:]+$','once')),cells));
            if ~separator, rows(end+1,:)=cellfun(@plain,cells,'UniformOutput',false); end %#ok<AGROW>
            k=k+1;
        end
        table=mlreportgen.dom.Table(rows);
        table.Width='100%';
        table.Style={mlreportgen.dom.FontFamily('Meiryo'),mlreportgen.dom.FontSize('8pt'), ...
            mlreportgen.dom.Border('solid','gray','0.5pt'), ...
            mlreportgen.dom.RowSep('solid','gray','0.5pt'), ...
            mlreportgen.dom.ColSep('solid','gray','0.5pt')};
        append(rpt,table);
        append(rpt,paragraph(' '));
        continue
    elseif startsWith(line,'### ')
        append(rpt,heading(3,line(5:end)));
    elseif startsWith(line,'## ')
        append(rpt,heading(2,line(4:end)));
    elseif startsWith(line,'# ')
        append(rpt,heading(1,line(3:end)));
    else
        append(rpt,paragraph(plain(line)));
    end
    k=k+1;
end
close(rpt);
fprintf('Model guide PDF saved: %s\n',output);
end

function p=paragraph(text)
p=mlreportgen.dom.Paragraph(text);
p.Style={mlreportgen.dom.FontFamily('Meiryo'),mlreportgen.dom.FontSize('10pt')};
end

function h=heading(level,text)
h=mlreportgen.dom.Heading(level,plain(text));
h.Style={mlreportgen.dom.FontFamily('Meiryo'), ...
    mlreportgen.dom.FontSize(sprintf('%dpt',20-level*2)),mlreportgen.dom.Bold(true)};
end

function text=plain(text)
text=strtrim(text);
text=regexprep(text,'\[([^\]]+)\]\([^\)]+\)','$1');
text=strrep(text,char(96),'');
end

function text=matlabLatex(text)
% MATLAB's LaTeX renderer supports arrays, but not bmatrix/boldsymbol.
text=regexprep(text,'\\mathbf\s*([A-Za-z])','\\mathbf{$1}');
text=regexprep(text,'\\boldsymbol\s*(\\[A-Za-z]+)','$1');
text=regexprep(text,'\\hat\s+([A-Za-z])','\\hat{$1}');
text=regexprep(text,'\\dot\s+([A-Za-z])','\\dot{$1}');
text=strrep(text,'\qquad','\qquad{}');
text=strrep(text,'\quad','\quad{}');
text=regexprep(text,'\{\\rm\s+([^}]+)\}','{\\mathrm{$1}}');
text=strrep(text,'\tfrac12','\frac{1}{2}');
while contains(text,'\begin{bmatrix}')
    [start,finish,tokens]=regexp(text,'\\begin\{bmatrix\}(.*?)\\end\{bmatrix\}','start','end','tokens','once');
    body=tokens{1};
    rows=regexp(body,'\\\\','split');
    columns=max(cellfun(@(row)sum(row=='&')+1,rows));
    replacement=['\left[\begin{array}{' repmat('c',1,columns) '}' body '\end{array}\right]'];
    text=[text(1:start-1) replacement text(finish+1:end)];
end
end

function path=renderEquation(markup,root,index)
folder=fullfile(root,'work','guide-equations');
if ~isfolder(folder), mkdir(folder); end
path=fullfile(folder,sprintf('equation-%02d.png',index));
fig=figure('Visible','off','Color','w','Position',[30 30 1800 320]);
ax=axes(fig,'Position',[0 0 1 1]);
axis(ax,'off');
t=text(ax,50,160,['$' markup '$'],'Units','pixels', ...
    'Interpreter','latex','FontUnits','points','FontSize',13,'VerticalAlignment','middle');
drawnow;
extent=t.Extent;
width=ceil(extent(3)+120); height=ceil(extent(4)+120);
for attempt=1:4
    screenDpi=get(groot,'ScreenPixelsPerInch');
    set(fig,'Position',[30 30 width height],'PaperUnits','inches', ...
        'PaperPositionMode','manual','PaperPosition',[0 0 width/screenDpi height/screenDpi], ...
        'PaperSize',[width/screenDpi height/screenDpi]);
    t.Position=[60 height/2 0];
    drawnow;
    % print honors the complete canvas. exportgraphics uses a tight text
    % extent that can omit the right stroke of tall LaTeX delimiters.
    print(fig,path,'-dpng','-r200');
    pixels=imread(path);
    ink=min(pixels(:,:,1:3),[],3)<245;
    [rows,columns]=find(ink);
    assert(~isempty(rows),'Guide:EmptyEquation','Equation image is empty.');
    margin=min([min(rows)-1,size(ink,1)-max(rows),min(columns)-1,size(ink,2)-max(columns)]);
    if margin>=12, break; end
    width=width+160; height=height+80;
end
assert(margin>=12,'Guide:ClippedEquation','Equation %d touches its canvas boundary.',index);
% Crop by actual rendered pixels, with explicit white padding retained.
padding=12;
pixels=pixels(min(rows)-padding:max(rows)+padding,min(columns)-padding:max(columns)+padding,:);
imwrite(pixels,path);
close(fig);
end
