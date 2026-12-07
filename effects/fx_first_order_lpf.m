function out = fx_rc_lpf(x, fs, params)
  if nargin == 0
    out.name = '1st-Order RC Lowpass Filter';
    out.param_names = {'Cutoff Freq fd (Hz)'};
    out.param_min = [20];
    out.param_max = [7500];
    out.param_default = [1000];
    return;
  end

  fd = params(1);

  % Keep fd strictly below Nyquist (fs/2) so tan(pi*fd/fs) stays finite
  fd = min(max(fd, 1), 0.49 * fs);

  % Pre-warped Bilinear Transform (Tustin) coefficients
  K  = tan((pi * fd) / fs);
  b0 = K / (K + 1);
  a1 = (K - 1) / (K + 1);

  % Transfer function H(z) = (b0 + b0*z^-1) / (1 + a1*z^-1)
  % Executes y[n] = b0*(x[n] + x[n-1]) - a1*y[n-1]
  b = [b0, b0];
  a = [1,  a1];

  out = filter(b, a, x);
end
