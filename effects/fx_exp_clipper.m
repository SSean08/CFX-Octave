function out = fx_exp_clipper(x, fs, params)
  if nargin == 0
    out.name = 'Exponential Clipper';
    out.param_names = {'d (Clipping Magnitude Cutoff)', 'Q (Slope of Clipping)'};
    out.param_min = [0.5, -0.95];
    out.param_max = [50.0, 0.95];
    out.param_default = [10.0, -0.2];
    return;
  ends

  d = params(1);
  Q = params(2);

  % Enforce Q ~= 0 to prevent division by zero in Q / (1 - exp(d*Q))
  if abs(Q) < 1e-6
    Q = 1e-6;
  end

  % Constant second term: cancels DC offset so f(0) = 0
  dc_offset_term = Q / (1 - exp(d * Q));

  % Compute first term: (x - Q) / (1 - exp(-d * (x - Q)))
  diff_xq = x - Q;
  term1 = zeros(size(x));

  % Guard against x == Q (0/0 singularity) using L'Hopital's limit: 1/d
  near_singular = abs(diff_xq) < 1e-7;
  valid = ~near_singular;

  % Cap exponent argument at 500 to prevent floating-point overflow (Inf)
  expo = min(-d * diff_xq(valid), 500);
  term1(valid) = diff_xq(valid) ./ (1 - exp(expo));
  term1(near_singular) = 1 / d;

  out = term1 + dc_offset_term;
end
