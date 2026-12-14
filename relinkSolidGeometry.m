function tbl = relinkSolidGeometry(mdl, varargin)
%RELINKSOLIDGEOMETRY  Fix geometry file paths in Simscape Multibody File Solid blocks.
%
%   tbl = relinkSolidGeometry(mdl)
%       Lists every File Solid geometry reference. Changes nothing.
%
%   tbl = relinkSolidGeometry(mdl,'Mode','basename')
%       Strips the folder from every path, leaving just the file name so it
%       resolves against the model folder / MATLAB path. This is usually
%       what you want after moving a model between machines.
%
%   tbl = relinkSolidGeometry(mdl,'Mode','rebase','Root','C:\cad')
%       Keeps the file name but points it at folder ROOT.
%
%   tbl = relinkSolidGeometry(mdl,'Mode','rebase','Root','C:\cad','Recursive',true)
%       As above, but searches ROOT and its subfolders for each file name.
%
%   tbl = relinkSolidGeometry(mdl,'Mode','replace','Replace',{'D:\old','C:\new'})
%       Substring swap on the existing path.
%
%   Other options:
%     'DryRun' (false)  Report what would change without writing it.
%     'Save'   (false)  save_system(mdl) when finished.
%
%   Note: the ExtGeomFileName field holds raw text, not a quoted MATLAB
%   expression, so values are read and written verbatim.

p = inputParser;
p.addParameter('Mode','list',@(x)any(strcmpi(x,{'list','basename','rebase','replace'})));
p.addParameter('Root','',@(x)ischar(x)||isstring(x));
p.addParameter('Replace',{},@(x)iscell(x) && (isempty(x) || numel(x)==2));
p.addParameter('Recursive',false,@(x)islogical(x)||isnumeric(x));
p.addParameter('DryRun',false,@(x)islogical(x)||isnumeric(x));
p.addParameter('Save',false,@(x)islogical(x)||isnumeric(x));
p.parse(varargin{:});
opt  = p.Results;
mode = lower(opt.Mode);

if strcmp(mode,'rebase') && isempty(opt.Root)
    error('relinkSolidGeometry:NoRoot','Mode ''rebase'' requires ''Root''.');
end
if strcmp(mode,'replace') && isempty(opt.Replace)
    error('relinkSolidGeometry:NoReplace','Mode ''replace'' requires ''Replace'',{old,new}.');
end

% Accept 'model', 'model.slx' or a full path to the model file.
[~, mdl, ~] = fileparts(char(mdl));
if ~bdIsLoaded(mdl)
    load_system(mdl);
end

blks = find_system(mdl,'LookUnderMasks','all','FollowLinks','on','MaskType','File Solid');

blockCol = {}; oldCol = {}; newCol = {}; statusCol = {};

for k = 1:numel(blks)
    blk = blks{k};
    old = char(get_param(blk,'ExtGeomFileName'));

    switch mode
        case 'list'
            new = old; status = 'listed';

        case 'basename'
            new = local_basename(old);
            status = ternary(strcmp(new,old),'unchanged','updated');

        case 'replace'
            new = strrep(old, opt.Replace{1}, opt.Replace{2});
            status = ternary(strcmp(new,old),'unchanged','updated');

        case 'rebase'
            fname = local_basename(old);
            if opt.Recursive
                hits = dir(fullfile(char(opt.Root),'**',fname));
                hits = hits(~[hits.isdir]);
                if isempty(hits)
                    new = old;
                    status = sprintf('NOT FOUND under %s', char(opt.Root));
                else
                    new = fullfile(hits(1).folder, hits(1).name);
                    status = 'updated';
                    if numel(hits) > 1
                        status = sprintf('updated (%d matches, took first)', numel(hits));
                    end
                end
            else
                new = fullfile(char(opt.Root), fname);
                status = 'updated';
                if exist(new,'file') ~= 2
                    status = 'updated (not on disk)';
                end
            end
    end

    writeIt = ~strcmp(mode,'list') && ~strcmp(status,'unchanged') && ...
              ~startsWith(status,'NOT FOUND');

    if writeIt && ~opt.DryRun
        set_param(blk,'ExtGeomFileName',new);
    elseif writeIt && opt.DryRun
        status = ['dry run: ' status];
    end

    blockCol{end+1,1}  = blk;   %#ok<*AGROW>
    oldCol{end+1,1}    = old;
    newCol{end+1,1}    = new;
    statusCol{end+1,1} = status;
end

tbl = table(blockCol, oldCol, newCol, statusCol, ...
    'VariableNames',{'Block','OldPath','NewPath','Status'});

fprintf('%d File Solid block(s) in %s.\n', height(tbl), mdl);
if ~isempty(tbl)
    disp(tbl(:,{'OldPath','NewPath','Status'}));
end

if opt.Save && ~opt.DryRun && ~strcmp(mode,'list')
    save_system(mdl);
    fprintf('Model saved.\n');
end
end

% ------------------------------------------------------------------------
function name = local_basename(pth)
% Handles both / and \ separators regardless of host platform.
idx = find(pth == '/' | pth == '\', 1, 'last');
if isempty(idx)
    name = pth;
else
    name = pth(idx+1:end);
end
end

function out = ternary(cond, a, b)
if cond, out = a; else, out = b; end
end