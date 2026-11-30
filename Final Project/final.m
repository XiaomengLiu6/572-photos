clear;
clc;
close all;

%% Step 1: Download the video from GitHub
url = 'https://raw.githubusercontent.com/XiaomengLiu6/572-photos/main/Final%20Project/IMG_28081.mov';
filename = 'IMG_28081.mov';

if ~isfile(filename)
    websave(filename, url);
end

%% Step 2: Read the video
v = VideoReader(filename);

% Display video properties
v.Width
v.Height
v.FrameRate
v.Duration

%% Step 3: Extract the first frame
frame = readFrame(v);

figure;
imshow(frame);
title('First Frame');

%% Step 4: Extract a frame at a specific time
v.CurrentTime = 3;
frame = readFrame(v);

figure;
imshow(frame);
title('Frame at 3 Seconds');

%% Step 5: Circle detection

times = [0, 3];

figure;

for i = 1:2

    % Extract frame
    v.CurrentTime = times(i);
    frame = readFrame(v);

    % Convert to grayscale
    gray = rgb2gray(frame);

    % Smooth the image to reduce background noise
    gray = imgaussfilt(gray, 2);

    % Detect circles
    [centers, radii, metric] = imfindcircles(gray, ...
        [175 215], ...
        'ObjectPolarity', 'bright', ...
        'Sensitivity', 0.95);

    % Display detection results
    subplot(1, 2, i);
    imshow(frame);
    hold on;

    % Select the strongest detected circle
    if ~isempty(radii)
        centers = centers(1,:);
        radii = radii(1);

        viscircles(centers, radii, 'Color', 'r');
    end

    title(['Circle Detection at ', ...
        num2str(times(i)), ' Seconds']);

    hold off;

end

% Check detection result
if isempty(radii)
    error('No circle detected in the sample frame.');
end

% Generate circular mask
[H, W, ~] = size(frame);
[X, Y] = meshgrid(1:W, 1:H);

cx = centers(1);
cy = centers(2);
r = radii;

mask = (X-cx).^2 + (Y-cy).^2 <= r^2;

figure;
imshow(mask);
title('Circular Mask');

%% Step 6: Warm color transformation

% Convert image to double
warmFrame = im2double(frame);

% Adjust RGB channels
warmFrame(:,:,1) = warmFrame(:,:,1) * 0.95;
warmFrame(:,:,2) = warmFrame(:,:,2) * 1.30;
warmFrame(:,:,3) = warmFrame(:,:,3) * 0.85;

% Restrict pixel values to [0, 1]
warmFrame = min(max(warmFrame, 0), 1);

% Convert back to uint8
warmFrame = im2uint8(warmFrame);

% Expand the mask to three channels
maskRGB = repmat(mask, [1 1 3]);

% Combine original and transformed images
output = frame;
output(maskRGB) = warmFrame(maskRGB);

figure;

subplot(1,3,1);
imshow(frame);
title('Original Frame');

subplot(1,3,2);
imshow(mask);
title('Binary Mask');

subplot(1,3,3);
imshow(output);
title('Magic Painting Window');

%% Step 7: Tracking mode selection

useSavedTracking = true;
feather = 3;

if useSavedTracking

    % Download saved tracking data from GitHub
    trackURL = 'https://raw.githubusercontent.com/XiaomengLiu6/572-photos/main/Final%20Project/ellipseTracking.mat';
    trackFile = 'ellipseTracking.mat';

    if ~isfile(trackFile)
        websave(trackFile, trackURL);
    end

    % Load saved tracking results
    load(trackFile, 'track', 'correctedTrack', 'smoothTrack');

    fprintf('Saved tracking results loaded.\n');

else

%% Step 7A: Ellipse detection and tracking

v.CurrentTime = 0;

% Tracking parameters
searchWidth = 55;
feather = 3;
maxMissing = 5;

% Store [cx, cy, a, b, theta]
track = [];
frameCount = 0;
manualCount = 0;

while hasFrame(v)

    frame = readFrame(v);
    frameCount = frameCount + 1;

    % Initialize current detection
    track(frameCount,:) = nan(1,5);

    if frameCount == 1

        % Manually initialize the inner ellipse
        track(frameCount,:) = selectEllipse(frame, []);

    else

        % Find previous valid detections
        valid = find(~isnan(track(:,1)));
        last = valid(end);

        predicted = track(last,:);
        gap = frameCount - last;

        % Predict movement using previous valid frames
        if length(valid) >= 2

            previous = valid(end-1);

            velocity = ...
                (track(last,1:2) - track(previous,1:2)) ...
                / (last - previous);

            % Limit excessive motion prediction
            if norm(velocity) > 45
                velocity = velocity * 45/norm(velocity);
            end

            predicted(1:2) = predicted(1:2) ...
                + 0.7 * velocity * gap;

        end

        % Detect the inner ellipse
        gray = im2double(rgb2gray(frame));
        gray = imgaussfilt(gray, 1.5);

        [detected, success] = refineEllipse( ...
            gray, predicted, searchWidth);

        if success

            track(frameCount,:) = detected;

        elseif gap >= maxMissing

            % Request correction instead of jumping
            % to an unrelated circle
            track(frameCount,:) = ...
                selectEllipse(frame, track(last,:));

            manualCount = manualCount + 1;

        end

    end

    if mod(frameCount,10) == 0
        fprintf('Tracking frame %d\n', frameCount);
    end

end

% Correct the last frame if necessary
if isnan(track(end,1))

    valid = find(~isnan(track(:,1)));

    track(end,:) = selectEllipse(frame, ...
        track(valid(end),:));

    manualCount = manualCount + 1;

end

fprintf('Total frames: %d\n', frameCount);
fprintf('Additional manual corrections: %d\n', manualCount);

%% Step 7B: Correct missing detections

validFrames = find(~isnan(track(:,1)));
missingFrames = find(isnan(track(:,1)));

fprintf('Interpolated frames: %d\n', ...
    length(missingFrames));

queryFrames = (1:frameCount)';

% Interpolate missing ellipse parameters
correctedTrack = interp1(validFrames, ...
    track(validFrames,:), queryFrames, 'linear');

% Light centered smoothing
smoothTrack = correctedTrack;

for i = 2:frameCount-1

    smoothTrack(i,:) = ...
        0.05 * correctedTrack(i-1,:) ...
        + 0.90 * correctedTrack(i,:) ...
        + 0.05 * correctedTrack(i+1,:);

end
% Save ellipse tracking results
save('ellipseTracking.mat', ...
    'track', 'correctedTrack', 'smoothTrack');
end

%% Step 7C: Apply warm filter and export video

v.CurrentTime = 0;

writer = VideoWriter('MagicPainting_Spring.mp4', ...
    'MPEG-4');

writer.FrameRate = v.FrameRate;
writer.Quality = 100;
open(writer);

[X, Y] = meshgrid(1:v.Width, 1:v.Height);

frameCount = 0;

while hasFrame(v)

    frame = readFrame(v);
    frameCount = frameCount + 1;

    % Obtain ellipse parameters
    cx = smoothTrack(frameCount,1);
    cy = smoothTrack(frameCount,2);
    a = smoothTrack(frameCount,3);
    b = smoothTrack(frameCount,4);
    theta = smoothTrack(frameCount,5);

    % Translate coordinates
    dx = X-cx;
    dy = Y-cy;

    % Rotate coordinates
    Xr = dx*cos(theta) + dy*sin(theta);
    Yr = -dx*sin(theta) + dy*cos(theta);

    % Normalized elliptical distance
    D = sqrt((Xr/a).^2 + (Yr/b).^2);

    % Feathered elliptical mask
    mask = min(max((1-D)*min(a,b)/feather,0),1);

    % Convert original frame to double
    original = im2double(frame);

    % Spring color transformation
    hsvFrame = rgb2hsv(original);

    % Separate HSV channels
    H = hsvFrame(:,:,1);
    S = hsvFrame(:,:,2);
    V = hsvFrame(:,:,3);

    % Identify yellow, brown and green areas
    vegetation = (H >= 0.02 & H <= 0.40) & S > 0.08;

    % Shift vegetation colors toward spring green
    H(vegetation) = 0.35 * H(vegetation) + 0.65 * 0.28;

    % Increase saturation
    S = min(S * 1.25, 1);

    % Increase brightness
    V = min(V * 1.08, 1);

    % Convert back to RGB
    hsvFrame = cat(3, H, S, V);
    warmFrame = hsv2rgb(hsvFrame);

    % Enhance green across the entire region
    %warmFrame(:,:,1) = warmFrame(:,:,1) * 0.95;
    %warmFrame(:,:,2) = warmFrame(:,:,2) * 1.20;
    %warmFrame(:,:,3) = warmFrame(:,:,3) * 0.90;

    % Restrict pixel values to [0, 1]
    warmFrame = min(max(warmFrame, 0), 1);

    % Expand mask
    maskRGB = repmat(mask,[1 1 3]);

    % Alpha blending
    output = original .* (1-maskRGB) ...
        + warmFrame .* maskRGB;

    output = im2uint8(output);

    % Save frame
    writeVideo(writer,output);

    if mod(frameCount,10) == 0
        fprintf('Processed %d frames\n',frameCount);
    end

end

close(writer);

fprintf('Video processing completed.\n');

%% Step 8: Display final video

implay('MagicPainting_Spring.mp4');

function p = selectEllipse(frame, reference)

fig = figure;
imshow(frame);

title('Draw ellipse along INNER boundary, then double-click');

roi = drawellipse('Color','r');
wait(roi);

p = [roi.Center, roi.SemiAxes, ...
    deg2rad(roi.RotationAngle)];

% Keep ellipse orientation consistent
if ~isempty(reference)

    angles = [p(5), p(5)+pi/2];

    diff = mod(angles-reference(5)+pi/2,pi)-pi/2;

    [~,idx] = min(abs(diff));

    if idx == 2
        p([3 4]) = p([4 3]);
    end

    p(5) = reference(5) + diff(idx);

end

close(fig);

end

function [p, success] = refineEllipse(gray, predicted, searchWidth)

    p = predicted;
    success = false;

    % Sample 72 directions around the ellipse
    phi = (0:71)' * 2*pi/72;

    cx = predicted(1);
    cy = predicted(2);
    a = predicted(3);
    b = predicted(4);
    theta = predicted(5);

    % Expected radial distance in each direction
    R = 1 ./ sqrt( ...
        (cos(phi-theta)/a).^2 + ...
        (sin(phi-theta)/b).^2);

    % Search near the predicted boundary
    offsets = -searchWidth:2:searchWidth;
    radii = R + offsets;

    % Sample slightly inside the boundary
    inside = interp2(gray, ...
        cx+(radii-5).*cos(phi), ...
        cy+(radii-5).*sin(phi), ...
        'linear', NaN);

    % Sample slightly outside the boundary
    outside = interp2(gray, ...
        cx+(radii+7).*cos(phi), ...
        cy+(radii+7).*sin(phi), ...
        'linear', NaN);

    % Prefer bright-to-dark transitions close
    % to the predicted boundary
    contrast = inside-outside;

    score = contrast - 0.0015*abs(offsets);

    score(~isfinite(score)) = -Inf;

    % Select strongest edge in each direction
    [bestScore, idx] = max(score,[],2);

    indices = sub2ind(size(radii), ...
        (1:length(phi))',idx);

    selectedR = radii(indices);
    selectedContrast = contrast(indices);

    % Reject weak or invalid boundary points
    valid = isfinite(bestScore) ...
        & selectedContrast > 0.045;

    if sum(valid) < 30
        return;
    end

    % Convert selected boundary points to coordinates
    px = cx + selectedR(valid).*cos(phi(valid));
    py = cy + selectedR(valid).*sin(phi(valid));

    % Scale optimization parameters
    scale = [20 20 15 15 0.25];

    objective = @(u) ellipseCost( ...
        predicted+(u-1).*scale, ...
        px,py,predicted,searchWidth) ...
        + 0.15*sum((u-1).^2);

    options = optimset( ...
        'Display','off', ...
        'MaxIter',400, ...
        'MaxFunEvals',1000);

    % Robust ellipse fitting
    u = fminsearch(objective,ones(1,5),options);

    candidate = predicted+(u-1).*scale;

    % Reject unrealistic ellipse parameters
    if any(~isfinite(candidate)) || ...
            norm(candidate(1:2)-predicted(1:2)) > searchWidth || ...
            any(candidate(3:4) < 100) || ...
            any(candidate(3:4) > 300) || ...
            any(abs(candidate(3:4)-predicted(3:4)) > 35)

        return;

    end

    % Validate fitted ellipse
    dx = px-candidate(1);
    dy = py-candidate(2);

    xr = dx*cos(candidate(5)) + dy*sin(candidate(5));
    yr = -dx*sin(candidate(5)) + dy*cos(candidate(5));

    residual = abs(sqrt( ...
        (xr/candidate(3)).^2 + ...
        (yr/candidate(4)).^2)-1) ...
        * min(candidate(3:4));

    inliers = residual < 8;

    % Check angular coverage
    angles = phi(valid);
    sectors = unique(floor(angles(inliers)/(pi/4)));

    if sum(inliers) >= 0.55*length(residual) ...
            && sum(inliers) >= 25 ...
            && length(sectors) >= 6

        p = candidate;
        success = true;

    end

end

function cost = ellipseCost(p,px,py,predicted,searchWidth)

cx = p(1);
cy = p(2);
a = p(3);
b = p(4);
theta = p(5);

% Reject unrealistic parameters
if any(~isfinite(p)) || ...
        a < 100 || b < 100 || ...
        a > 300 || b > 300 || ...
        norm(p(1:2)-predicted(1:2)) > searchWidth || ...
        any(abs(p(3:4)-predicted(3:4)) > 35)

    cost = 1e6;
    return;

end

% Translate and rotate coordinates
dx = px-cx;
dy = py-cy;

xr = dx*cos(theta) + dy*sin(theta);
yr = -dx*sin(theta) + dy*cos(theta);

% Approximate geometric residual
residual = (sqrt((xr/a).^2+(yr/b).^2)-1) ...
    * min(a,b);

% Robust loss to reduce influence of outliers
cost = mean(sqrt(residual.^2+4^2)-4);

end

