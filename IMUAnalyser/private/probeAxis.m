function kind = probeAxis(x)
% Which probes a plot tab with x axis x (a key of plotTabItems) uses:
% 't' (s), 'd' (m), 'v' (km/h), or '' if it can't have any. Time and distance
% only go up, and a speed is probed where it is first reached; any other
% channel takes the same value many times, so a probe would mean nothing.
kind = '';
switch x
    case 'tRunS'
        kind = 't';
    case 'dRun'
        kind = 'd';
    case {'speed', 'gnss', 'inv'}
        kind = 'v';
end
end
