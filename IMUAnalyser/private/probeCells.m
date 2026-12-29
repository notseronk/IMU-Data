function D = probeCells(T, ref)
% The table of probeTable as text for the screen: times and g to 2 decimals,
% the rest to 1, a dash where the curve never gets there. ref = the curve
% the gaps are to, numbered as in its first probe.
nC = max(1, find([T{:, 1}; NaN] ~= T{1, 1}, 1) - 1);     % curves per probe
D = cell(height(T), width(T));
for c = 1:width(T)
    head = T.Properties.VariableNames{c};
    if c == 2
        D(:, c) = T{:, c};
        continue;
    end
    fmt = '%.1f';
    if c == 1
        D(:, c) = arrayfun(@probeText, T{:, c}, 'UniformOutput', false);
        continue;
    end
    if contains(head, '(s)') || ~isempty(regexp(head, '\<g\>', 'once'))
        fmt = '%.2f';
    end
    gap = startsWith(head, 'Gap');
    if gap
        fmt = strrep(fmt, '%', '%+');
    end
    x = T{:, c};
    for q = 1:numel(x)
        if gap && mod(q - 1, nC) + 1 == ref
            D{q, c} = 'reference';
        elseif isnan(x(q))
            D{q, c} = char(8211);
        else
            D{q, c} = sprintf(fmt, x(q));
        end
    end
end
end
