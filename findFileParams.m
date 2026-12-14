function tbl = findFileParams(mdl)
%FINDFILEPARAMS  Dump every parameter whose name looks like a file path.
%
%   findFileParams('HuskyFullSim')
%
%   Scans every block in the model (including under masks and library
%   links) and reports any parameter whose name contains 'File', along with
%   the block's type. Use this to discover what your solids actually call
%   their geometry parameter.

[~, mdl, ~] = fileparts(char(mdl));
if ~bdIsLoaded(mdl)
    load_system(mdl);
end

blks = find_system(mdl, 'LookUnderMasks','all', 'FollowLinks','on', 'Type','Block');
fprintf('Scanning %d blocks in %s...\n', numel(blks), mdl);

blockCol = {}; typeCol = {}; paramCol = {}; valCol = {};

for k = 1:numel(blks)
    blk = blks{k};
    try
        props = fieldnames(get_param(blk,'ObjectParameters'));
    catch
        continue
    end

    hits = props(contains(props, 'File', 'IgnoreCase', true));
    for j = 1:numel(hits)
        try
            v = get_param(blk, hits{j});
        catch
            continue
        end
        if ~(ischar(v) || isstring(v)) || isempty(char(v)), continue; end

        blockCol{end+1,1} = blk;                      %#ok<*AGROW>
        typeCol{end+1,1}  = local_type(blk);
        paramCol{end+1,1} = hits{j};
        valCol{end+1,1}   = char(v);
    end
end

tbl = table(blockCol, typeCol, paramCol, valCol, ...
    'VariableNames', {'Block','BlockType','Parameter','Value'});

fprintf('%d file-ish parameter(s) found.\n', height(tbl));
if ~isempty(tbl)
    disp(unique(tbl(:, {'BlockType','Parameter'})));
    disp(tbl(:, {'Parameter','Value'}));
end

% Also report what kinds of masked blocks exist, to spot the solids.
mt = get_param(blks, 'MaskType');
mt = mt(~cellfun(@isempty, mt));
if ~isempty(mt)
    fprintf('\nMask types present in the model:\n');
    disp(unique(mt));
end
end

function t = local_type(blk)
t = get_param(blk, 'MaskType');
if isempty(t)
    t = get_param(blk, 'BlockType');
end
end