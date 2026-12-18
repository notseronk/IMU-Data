function addTips(h, varargin)
% Custom data-tip rows: addTips(h, 'Label', values, 'Label', values, ...)
% values = one per plotted point (numeric or text). Numbers get 3 decimals
% if the label is in g, whole numbers none, everything else 2.
rows = [];
for k = 1:2:numel(varargin)
    lab = varargin{k};
    val = varargin{k + 1};
    if isnumeric(val) || islogical(val)
        fmt = '%.2f';
        if contains(lab, '(g)') || contains(lab, ' g')
            fmt = '%.3f';
        end
        if all(mod(val(~isnan(val)), 1) == 0)
            fmt = '%d';
        end
        rows = [rows, dataTipTextRow(lab, double(val(:)), fmt)]; %#ok<AGROW>
    else
        rows = [rows, dataTipTextRow(lab, cellstr(string(val(:))))]; %#ok<AGROW>
    end
end
h.DataTipTemplate.DataTipRows = rows;
end
