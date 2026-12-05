function out = fx_biquad_lpf(x, fs, params)
  if nargin == 0
    out.name = 'IIR Lowpass Filter';
    out.param_names = {'Cutoff Freq (Hz)', 'Resonance (Q)'};
    out.param_min = [150, 0.5];
    out.param_max = [4000, 6.0];
    out.param_default = [800, 1.0];
    return;
  end

  fc = params(1);
  Q  = params(2);

  % Bilinear transform biquad coefficients
  w0 = 2 * pi * fc / fs;
  alpha = sin(w0) / (2 * Q);
  cos_w0 = cos(w0);

  b0 = (1 - cos_w0) / 2;
  b1 =  1 - cos_w0;
  b2 = (1 - cos_w0) / 2;
  a0 =  1 + alpha;
  a1 = -2 * cos_w0;
  a2 =  1 - alpha;

  b = [b0, b1, b2] / a0;
  a = [1,  a1/a0, a2/a0];

  out = filter(b, a, x);
end