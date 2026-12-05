function out = fx_echo(x, fs, params)
  if nargin == 0
    out.name = 'Feedback Echo';
    out.param_names = {'Delay Time (s)', 'Feedback Gain', 'Wet/Dry Mix'};
    out.param_min = [0.05, 0.0, 0.0];
    out.param_max = [0.80, 0.85, 1.0];
    out.param_default = [0.25, 0.50, 0.45];
    return;
  end

  delay_sec = params(1);
  feedback  = params(2);
  mix       = params(3);

  D = max(1, round(delay_sec * fs));

  % Transfer function H(z) = z^(-D) / (1 - feedback * z^(-D))
  b = [zeros(1, D), 1];
  a = [1, zeros(1, D-1), -feedback];

  wet = filter(b, a, x);
  out = (1 - mix) * x + mix * wet;
end