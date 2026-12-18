function corners = nameCornersByPlace(corners, r, posX, posY)
% Name the corner passes of run r by where they are on track (GNSS
% position at the apex): passes turning the same way with apexes within
% 6 m of each other are the same corner. Corners are numbered T1, T2, ...
% in the order the run first reaches them. A place passed only once is
% left unnamed (e.g. driving into the pits), unless no place is passed
% twice (a single lap), when every corner is named.
% 6 m: on the Jubilee logs passes of one corner scatter ~5 m (90th pct),
% and different corners turning the same way are at least ~7 m apart.
[~, CRN] = columnIndex();
k = find(corners(:, CRN.run) == r);
k = k(isfinite(posX(corners(k, CRN.apexIdx))));
if isempty(k), return; end
% time order
k = sortrows([corners(k, CRN.apexIdx), k]);
k = k(:, 2);
% centre, direction, passes
cx = zeros(0, 1);
cy = cx;
cdir = cx;
cn = cx;
member = zeros(numel(k), 1);
for i = 1:numel(k)
    a = corners(k(i), CRN.apexIdx);
    d = hypot(cx - posX(a), cy - posY(a));
    d(cdir ~= corners(k(i), CRN.dir)) = Inf;
    [dm, c] = min(d);
    if isempty(dm) || dm > 6
        cx(end + 1, 1) = posX(a); %#ok<AGROW>
        cy(end + 1, 1) = posY(a); %#ok<AGROW>
        cdir(end + 1, 1) = corners(k(i), CRN.dir); %#ok<AGROW>
        cn(end + 1, 1) = 0; %#ok<AGROW>
        c = numel(cx);
    end
    cn(c) = cn(c) + 1;                                  % running mean of the centre
    cx(c) = cx(c) + (posX(a) - cx(c)) / cn(c);
    cy(c) = cy(c) + (posY(a) - cy(c)) / cn(c);
    member(i) = c;
end
named = cn >= 2;
if ~any(named)
    named = true(size(cn));
end
order = unique(member(named(member)), 'stable');       % clusters in order first reached
turnNo = zeros(size(cn));
turnNo(order) = 1:numel(order);
corners(k, CRN.turn) = turnNo(member);
end
