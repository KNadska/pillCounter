function dataset = generatePillDataset(outDir, nPerScenario, imgSize)
%GENERATEPILLDATASET Generuje syntetyczny zbiór testowy z prawdą (ground truth).
%   dataset = generatePillDataset()                      -> data/synthetic, 5 obrazów/scenariusz
%   dataset = generatePillDataset(outDir, nPerScenario, imgSize)
%   Zapisuje obrazy PNG, plik dataset.mat (struktura z GT) i ground_truth.csv.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if exist('OCTAVE_VERSION', 'builtin'), pkg load image; end
if nargin < 1 || isempty(outDir), outDir = fullfile(root, 'data', 'synthetic'); end
if nargin < 2 || isempty(nPerScenario), nPerScenario = 5; end
if nargin < 3 || isempty(imgSize), imgSize = [600 800]; end
if ~exist(outDir, 'dir'), mkdir(outDir); end

[names, descr] = pillScenarios();
dataset = struct('file', {}, 'scenario', {}, 'description', {}, 'seed', {}, 'gt', {});
k = 0;
for s = 1:numel(names)
    for i = 1:nPerScenario
        k = k + 1;
        seed = 1000 * s + i;
        [I, gt] = pillSynthImage(names{s}, seed, imgSize);
        file = sprintf('%s_%02d.png', names{s}, i);
        imwrite(I, fullfile(outDir, file));
        dataset(k).file = file;
        dataset(k).scenario = names{s};
        dataset(k).description = descr{s};
        dataset(k).seed = seed;
        dataset(k).gt = gt;
        fprintf('[%3d] %-28s tabletek: %2d\n', k, file, gt.count);
    end
end
save(fullfile(outDir, 'dataset.mat'), 'dataset');
fid = fopen(fullfile(outDir, 'ground_truth.csv'), 'w', 'n', 'UTF-8');
fprintf(fid, 'plik;scenariusz;liczba_tabletek\n');
for k = 1:numel(dataset)
    fprintf(fid, '%s;%s;%d\n', dataset(k).file, dataset(k).scenario, dataset(k).gt.count);
end
fclose(fid);
fprintf('Zapisano %d obrazów w %s\n', numel(dataset), outDir);
end
