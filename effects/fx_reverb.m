function out = fx_reverb(x, fs, params)
  if nargin == 0
    out.name = 'Schroeder Reverb';
    out.param_names = {'Room Size', 'Decay (Feedback)', 'Wet/Dry Mix'};
    out.param_min = [0.20, 0.10, 0.00];
    out.param_max = [1.50, 0.90, 1.00];
    out.param_default = [0.75, 0.78, 0.35];
    return;
  end

  room_size = params(1);
  decay     = params(2);
  mix       = params(3);

  % Base delay lengths (samples at 44.1 kHz) snapped to mutually prime integers
  base_comb_delays = [1301, 1511, 1747, 1987];
  scale = (fs / 44100) * room_size;

  comb_delays = zeros(1, 4);
  for k = 1:4
    D = max(3, round(base_comb_delays(k) * scale));
    if mod(D, 2) == 0
      D = D + 1;
    end
    while ~isprime(D)
      D = D + 2;
    end
    comb_delays(k) = D;
  end

  % 1. Four Parallel Feedback Comb Filters: H_k(z) = z^(-D_k) / (1 - g_k * z^(-D_k))
  comb_sum = zeros(size(x));
  D1 = comb_delays(1);
  for k = 1:4
    D = comb_delays(k);
    % Scale feedback gain by delay ratio so all 4 branches decay at the same RT60 rate
    g = decay ^ (D / D1);
    b = [zeros(1, D), 1];
    a = [1, zeros(1, D - 1), -g];
    comb_sum = comb_sum + filter(b, a, x);
  end
  wet = comb_sum / 4;

  % 2. Two Cascaded All-Pass Filters for echo diffusion:
  %    H_ap(z) = (-g_ap + z^(-M)) / (1 - g_ap * z^(-M))
  base_ap_delays = [223, 73];
  g_ap = 0.7;
  for m = 1:2
    M = max(3, round(base_ap_delays(m) * (fs / 44100)));
    if mod(M, 2) == 0
      M = M + 1;
    end
    while ~isprime(M)
      M = M + 2;
    end
    b_ap = [-g_ap, zeros(1, M - 1), 1];
    a_ap = [1, zeros(1, M - 1), -g_ap];
    wet = filter(b_ap, a_ap, wet);
  end

  % 3. Wet/Dry Mix
  out = (1 - mix) * x + mix * wet;
end
