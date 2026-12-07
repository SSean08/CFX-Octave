function out = fx_pitch(x, fs, params)
  if nargin == 0
    out.name = 'Pitch Shifter';
    out.param_names = {'Pitch Shift (Semitones)', 'Window Size (ms)', 'Wet/Dry Mix'};
    out.param_min = [-12.0, 20.0, 0.0];
    out.param_max = [12.0, 100.0, 1.0];
    out.param_default = [4.0, 50.0, 1.0];
    return;
  end

  semitones = params(1);
  win_ms    = params(2);
  mix       = params(3);

  % Pitch scaling factor: +12 semitones = 2.0x (octave up), -12 = 0.5x (octave down)
  alpha = 2 ^ (semitones / 12);

  if abs(alpha - 1.0) < 1e-6
    wet = x;
  else
    N = length(x);
    W = max(16, round((win_ms / 1000) * fs));

    % Phase ramp rate across the delay buffer of length W
    step = abs(1.0 - alpha) / W;
    n = (0:N-1)';

    % Two sawtooth LFO phases 180 degrees (0.5 cycles) out of phase
    phi1 = mod(n * step, 1.0);
    phi2 = mod(phi1 + 0.5, 1.0);

    % Delay trajectories: shrink delay when pitching up, grow delay when pitching down
    if alpha > 1.0
      d1 = W * (1.0 - phi1);
      d2 = W * (1.0 - phi2);
    else
      d1 = W * phi1;
      d2 = W * phi2;
    end

    % Complementary Hann windows: w1 + w2 = sin^2(pi*phi1) + cos^2(pi*phi1) = 1
    w1 = 0.5 * (1.0 - cos(2.0 * pi * phi1));
    w2 = 0.5 * (1.0 - cos(2.0 * pi * phi2));

    % Zero-padded buffer for safe fractional-sample linear interpolation
    x_pad = [zeros(W + 2, 1); x; 0];
    idx = (1:N)' + W + 2;

    % Tap 1 fractional delay read
    pos1 = idx - d1;
    i1   = floor(pos1);
    f1   = pos1 - i1;
    tap1 = (1.0 - f1) .* x_pad(i1) + f1 .* x_pad(i1 + 1);

    % Tap 2 fractional delay read
    pos2 = idx - d2;
    i2   = floor(pos2);
    f2   = pos2 - i2;
    tap2 = (1.0 - f2) .* x_pad(i2) + f2 .* x_pad(i2 + 1);

    wet = w1 .* tap1 + w2 .* tap2;
  end

  out = (1.0 - mix) * x + mix * wet;
end
