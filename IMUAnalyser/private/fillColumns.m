function fillColumns(tbl, w)
% Weighted column widths ('2x' = twice the share; whole numbers only).
% Needs R2021a+; older releases fall back to 'auto'.
try
    tbl.ColumnWidth = w;
catch
    tbl.ColumnWidth = 'auto';
end
end
