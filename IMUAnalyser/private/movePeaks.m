function movePeaks(h, K, pts, which)
% Put the marks h (plotPeaks) of the lines K at the points pts (peakPoints).
% which: 'max', 'min' or 'both'; the other marks stay hidden.
if ~all(isgraphics(h(:))), return; end                 % the plot was closed or redrawn
xl = h(1).Parent.XLim;
for k = 1:numel(K)
    x = [pts(k).xMax, pts(k).xMin];
    y = [pts(k).max, pts(k).min];
    show = [~strcmp(which, 'min'), ~strcmp(which, 'max')] & ~isnan(y);
    for m = 1:2
        set(h(k, m), 'XData', x(m), 'YData', y(m), 'Visible', show(m));
        if size(h, 2) > 2
            side = 'center';                           % at the ends: inwards, off the axis numbers
            if x(m) < xl(1) + 0.04 * diff(xl)
                side = 'left';
            elseif x(m) > xl(2) - 0.04 * diff(xl)
                side = 'right';
            end
            txt = {peakText(y(m), K(k).unit), ' '};    % the blank line keeps it clear of the mark
            if m == 2
                txt = flip(txt);
            end
            set(h(k, 2 + m), 'Position', [x(m) y(m) 0], 'String', txt, ...
                'HorizontalAlignment', side, 'Visible', show(m));
        end
    end
end
end
