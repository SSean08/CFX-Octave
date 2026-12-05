function out = fx_robot(x, fs, params)
  if nargin == 0
    out.name = 'Robot Ring Modulator';
    out.param_names = {'Carrier Freq (Hz)', 'Wet/Dry Mix'};
    out.param_min = [15, 0.0];
    out.param_max = [250, 1.0];
    out.param_default = [55, 0.85];
    return;
  end

  fc  = params(1);
  mix = params(2);

  n = (0:length(x)-1)';
  carrier = cos(2 * pi * fc * n / fs);
  wet = x .* carrier;

  out = (1 - mix) * x + mix * wet;
end