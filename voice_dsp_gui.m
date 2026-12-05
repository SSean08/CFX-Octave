function voice_dsp_gui()
  clc; close all;
  
  % Ensure effects folder exists and is on the path
  if ~exist('effects', 'dir')
    error('Missing "effects" folder. Create it and place fx_*.m files inside.');
  end
  addpath('effects');

  % 1. Discover all effect plugins automatically
  plugins = load_plugins('effects');
  if isempty(plugins)
    error('No fx_*.m effect files found in effects/ directory.');
  end

  % 2. Initialize Application State
  state.fs = 44100;
  t_default = (0:state.fs*1.5 - 1)' / state.fs;
  % Default test voice-like harmonic signal if no file is loaded yet
  state.raw_audio = 0.4 * sin(2*pi*150*t_default) .* (0.5 + 0.5*sin(2*pi*3*t_default)) ...
                  + 0.2 * sin(2*pi*450*t_default);
  state.proc_audio = state.raw_audio;
  state.plugins = plugins;
  state.chain = {};          % Cell array of active cascaded effect structs
  state.selected_idx = 0;    % Currently selected block in the cascade
  state.player = [];

  % 3. Build GNU Octave Compatible Figure & Controls
  fig = figure('Name', 'Modular Voice DSP Processor (GNU Octave)', ...
               'NumberTitle', 'off', ...
               'Position', [100, 80, 1100, 680], ...
               'MenuBar', 'none', ...
               'Resize', 'on');

  % --- Top Bar: Audio I/O & Playback ---
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Record Mic (3s)', ...
            'Units', 'normalized', 'Position', [0.02, 0.93, 0.12, 0.05], ...
            'Callback', @cb_record);
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Load WAV', ...
            'Units', 'normalized', 'Position', [0.15, 0.93, 0.10, 0.05], ...
            'Callback', @cb_load_wav);
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Save Output WAV', ...
            'Units', 'normalized', 'Position', [0.26, 0.93, 0.12, 0.05], ...
            'Callback', @cb_save_wav);

  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Play Original', ...
            'Units', 'normalized', 'Position', [0.42, 0.93, 0.11, 0.05], ...
            'Callback', {@cb_play, 'raw'});
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Play Cascaded', ...
            'Units', 'normalized', 'Position', [0.54, 0.93, 0.11, 0.05], ...
            'Callback', {@cb_play, 'proc'});
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Stop', ...
            'Units', 'normalized', 'Position', [0.66, 0.93, 0.07, 0.05], ...
            'Callback', @cb_stop);

  state.lbl_status = uicontrol(fig, 'Style', 'text', ...
            'String', 'Ready (Default test tone loaded)', ...
            'HorizontalAlignment', 'left', ...
            'Units', 'normalized', 'Position', [0.75, 0.93, 0.23, 0.045]);

  % --- Left Panel: Available Effect Plugins ---
  uicontrol(fig, 'Style', 'text', 'String', 'Available Effects (effects/)', ...
            'FontWeight', 'bold', 'HorizontalAlignment', 'left', ...
            'Units', 'normalized', 'Position', [0.02, 0.87, 0.22, 0.035]);

  plugin_names = cellfun(@(p) p.name, plugins, 'UniformOutput', false);
  state.lst_plugins = uicontrol(fig, 'Style', 'listbox', 'String', plugin_names, ...
            'Units', 'normalized', 'Position', [0.02, 0.62, 0.22, 0.25]);

  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Add to Cascade ->', ...
            'Units', 'normalized', 'Position', [0.02, 0.56, 0.22, 0.05], ...
            'Callback', @cb_add_effect);

  % --- Middle-Left Panel: Active Cascaded Chain ---
  uicontrol(fig, 'Style', 'text', 'String', 'Active Cascade Order (Top -> Bottom)', ...
            'FontWeight', 'bold', 'HorizontalAlignment', 'left', ...
            'Units', 'normalized', 'Position', [0.02, 0.50, 0.22, 0.035]);

  state.lst_chain = uicontrol(fig, 'Style', 'listbox', 'String', {}, ...
            'Units', 'normalized', 'Position', [0.02, 0.24, 0.22, 0.26], ...
            'Callback', @cb_select_chain);

  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Move Up', ...
            'Units', 'normalized', 'Position', [0.02, 0.18, 0.105, 0.045], ...
            'Callback', {@cb_move_effect, -1});
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Move Down', ...
            'Units', 'normalized', 'Position', [0.135, 0.18, 0.105, 0.045], ...
            'Callback', {@cb_move_effect, 1});
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Bypass / Enable', ...
            'Units', 'normalized', 'Position', [0.02, 0.125, 0.105, 0.045], ...
            'Callback', @cb_toggle_effect);
  uicontrol(fig, 'Style', 'pushbutton', 'String', 'Remove', ...
            'Units', 'normalized', 'Position', [0.135, 0.125, 0.105, 0.045], ...
            'Callback', @cb_remove_effect);

  % --- Right Panel: Signal Visualizations ---
  state.ax_time = axes('Parent', fig, 'Position', [0.30, 0.58, 0.67, 0.30]);
  state.ax_freq = axes('Parent', fig, 'Position', [0.30, 0.20, 0.67, 0.30]);

  % --- Bottom Panel: Dynamic Parameter Sliders (Up to 3 per effect) ---
  state.lbl_param_header = uicontrol(fig, 'Style', 'text', ...
            'String', 'Select an effect in the cascade chain to edit parameters', ...
            'FontWeight', 'bold', 'HorizontalAlignment', 'left', ...
            'Units', 'normalized', 'Position', [0.30, 0.11, 0.67, 0.035]);

  for k = 1:3
    x_pos = 0.30 + (k - 1) * 0.23;
    state.param_lbl(k) = uicontrol(fig, 'Style', 'text', 'String', '', ...
              'HorizontalAlignment', 'left', 'Visible', 'off', ...
              'Units', 'normalized', 'Position', [x_pos, 0.075, 0.21, 0.03]);
    state.param_sld(k) = uicontrol(fig, 'Style', 'slider', ...
              'Min', 0, 'Max', 1, 'Value', 0.5, 'Visible', 'off', ...
              'Units', 'normalized', 'Position', [x_pos, 0.03, 0.21, 0.04], ...
              'Callback', {@cb_slider_change, k});
  end

  guidata(fig, state);
  process_and_plot(fig);
end

%% ========================================================================
%  PLUGIN LOADER & CASCADE DSP ENGINE
%  ========================================================================
function plugins = load_plugins(folder_path)
  files = dir(fullfile(folder_path, 'fx_*.m'));
  plugins = {};
  for i = 1:length(files)
    func_name = files(i).name(1:end-2); % Strip '.m'
    meta = feval(func_name);            % 0-arg call returns metadata struct
    meta.func_name = func_name;
    plugins{end+1} = meta;
  end
end

function process_and_plot(fig)
  state = guidata(fig);
  sig = state.raw_audio;

  % Cascade signal sequentially through every enabled block
  for i = 1:length(state.chain)
    blk = state.chain{i};
    if blk.enabled
      sig = feval(blk.func_name, sig, state.fs, blk.params);
      sig = sig(:); % Enforce column vector consistency
    end
  end

  % Prevent digital clipping if cascaded gains exceed [-1, 1]
  peak = max(abs(sig));
  if peak > 1.0
    sig = sig / peak;
  end
  state.proc_audio = sig;
  guidata(fig, state);

  % Update Time-Domain Plot
  axes(state.ax_time);
  cla;
  t = (0:length(state.raw_audio)-1) / state.fs;
  plot(t, state.raw_audio, 'Color', [0.65 0.65 0.65], 'LineWidth', 1); hold on;
  plot(t, state.proc_audio, 'b-', 'LineWidth', 1);
  grid on; xlim([0 max(t)]); ylim([-1.1 1.1]);
  title('Time-Domain Waveform');
  xlabel('Time (s)'); ylabel('Amplitude');
  legend('Original', 'Cascaded Output', 'Location', 'northeast');

  % Update Magnitude Spectrum (FFT) Plot
  axes(state.ax_freq);
  cla;
  N = min(length(state.raw_audio), 65536);
  Nfft = 2^nextpow2(N);
  f = linspace(0, state.fs/2, Nfft/2 + 1);
  
  X_raw = abs(fft(state.raw_audio(1:N), Nfft))(1:Nfft/2 + 1) / N;
  X_prc = abs(fft(state.proc_audio(1:N), Nfft))(1:Nfft/2 + 1) / N;
  
  plot(f, 20*log10(X_raw + 1e-12), 'Color', [0.65 0.65 0.65]); hold on;
  plot(f, 20*log10(X_prc + 1e-12), 'r-');
  grid on; xlim([0 min(8000, state.fs/2)]); ylim([-100 0]);
  title('Magnitude Spectrum (0 - 8 kHz Voice Band)');
  xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)');
  legend('Original', 'Cascaded Output', 'Location', 'northeast');
end

%% ========================================================================
%  GUI CALLBACKS
%  ========================================================================
function cb_add_effect(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  idx = get(state.lst_plugins, 'Value');
  proto = state.plugins{idx};

  new_blk.name = proto.name;
  new_blk.func_name = proto.func_name;
  new_blk.param_names = proto.param_names;
  new_blk.param_min = proto.param_min;
  new_blk.param_max = proto.param_max;
  new_blk.params = proto.param_default;
  new_blk.enabled = true;

  state.chain{end+1} = new_blk;
  state.selected_idx = length(state.chain);
  guidata(fig, state);

  refresh_chain_ui(fig);
  process_and_plot(fig);
end

function cb_remove_effect(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  idx = state.selected_idx;
  if idx < 1 || idx > length(state.chain), return; end

  state.chain(idx) = [];
  state.selected_idx = min(idx, length(state.chain));
  guidata(fig, state);

  refresh_chain_ui(fig);
  process_and_plot(fig);
end

function cb_move_effect(src, ~, direction)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  idx = state.selected_idx;
  new_idx = idx + direction;
  if idx < 1 || new_idx < 1 || new_idx > length(state.chain), return; end

  tmp = state.chain{idx};
  state.chain{idx} = state.chain{new_idx};
  state.chain{new_idx} = tmp;
  state.selected_idx = new_idx;
  guidata(fig, state);

  refresh_chain_ui(fig);
  process_and_plot(fig);
end

function cb_toggle_effect(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  idx = state.selected_idx;
  if idx < 1 || idx > length(state.chain), return; end

  state.chain{idx}.enabled = ~state.chain{idx}.enabled;
  guidata(fig, state);

  refresh_chain_ui(fig);
  process_and_plot(fig);
end

function cb_select_chain(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  state.selected_idx = get(state.lst_chain, 'Value');
  guidata(fig, state);
  refresh_chain_ui(fig);
end

function cb_slider_change(src, ~, param_idx)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  idx = state.selected_idx;
  if idx < 1 || idx > length(state.chain), return; end

  val = get(src, 'Value');
  state.chain{idx}.params(param_idx) = val;
  set(state.param_lbl(param_idx), 'String', ...
      sprintf('%s: %.2f', state.chain{idx}.param_names{param_idx}, val));
  guidata(fig, state);

  process_and_plot(fig);
end

function refresh_chain_ui(fig)
  state = guidata(fig);
  items = {};
  for i = 1:length(state.chain)
    tag = '[ON] ';
    if ~state.chain{i}.enabled, tag = '[BYPASS] '; end
    items{i} = sprintf('%d. %s%s', i, tag, state.chain{i}.name);
  end
  set(state.lst_chain, 'String', items);

  idx = state.selected_idx;
  if idx >= 1 && idx <= length(state.chain)
    set(state.lst_chain, 'Value', idx);
    blk = state.chain{idx};
    set(state.lbl_param_header, 'String', sprintf('Parameters: %s', blk.name));
    num_p = length(blk.params);

    for k = 1:3
      if k <= num_p
        % Safe slider range assignment for GNU Octave
        set(state.param_sld(k), 'Min', -1e9, 'Max', 1e9);
        set(state.param_sld(k), 'Value', blk.params(k));
        set(state.param_sld(k), 'Min', blk.param_min(k), 'Max', blk.param_max(k));
        set(state.param_sld(k), 'Visible', 'on');
        set(state.param_lbl(k), 'String', ...
            sprintf('%s: %.2f', blk.param_names{k}, blk.params(k)), 'Visible', 'on');
      else
        set(state.param_sld(k), 'Visible', 'off');
        set(state.param_lbl(k), 'Visible', 'off');
      end
    end
  else
    set(state.lbl_param_header, 'String', 'Select an effect in the cascade chain to edit parameters');
    for k = 1:3
      set(state.param_sld(k), 'Visible', 'off');
      set(state.param_lbl(k), 'Visible', 'off');
    end
  end
end

%% ========================================================================
%  AUDIO RECORDING, FILE I/O, AND PLAYBACK
%  ========================================================================
function cb_record(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  try
    set(state.lbl_status, 'String', 'Recording 3 seconds... Speak now!');
    drawnow;
    rec = audiorecorder(state.fs, 16, 1);
    recordblocking(rec, 3);
    y = getaudiodata(rec);
    if max(abs(y)) > 0
      y = y / max(abs(y)) * 0.9; % Normalize mic input
    end
    state.raw_audio = y(:);
    set(state.lbl_status, 'String', 'Recorded 3.0s voice clip');
    guidata(fig, state);
    process_and_plot(fig);
  catch err
    set(state.lbl_status, 'String', ['Mic error: ' err.message]);
  end
end

function cb_load_wav(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  [fname, fpath] = uigetfile({'*.wav;*.ogg;*.flac', 'Audio Files'}, 'Select Voice File');
  if isequal(fname, 0), return; end

  [y, fs] = audioread(fullfile(fpath, fname));
  y = mean(y, 2); % Convert stereo to mono if needed
  state.raw_audio = y(:);
  state.fs = fs;
  set(state.lbl_status, 'String', sprintf('Loaded: %s (%d Hz)', fname, fs));
  guidata(fig, state);
  process_and_plot(fig);
end

function cb_save_wav(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  [fname, fpath] = uiputfile('processed_voice.wav', 'Save Cascaded Output');
  if isequal(fname, 0), return; end

  audiowrite(fullfile(fpath, fname), state.proc_audio, state.fs);
  set(state.lbl_status, 'String', ['Saved: ' fname]);
end

function cb_play(src, ~, mode)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  cb_stop(src, []);

  sig = state.proc_audio;
  if strcmp(mode, 'raw'), sig = state.raw_audio; end

  try
    state.player = audioplayer(sig, state.fs);
    play(state.player);
    guidata(fig, state);
  catch
    sound(sig, state.fs);
  end
end

function cb_stop(src, ~)
  fig = ancestor(src, 'figure');
  state = guidata(fig);
  if ~isempty(state.player)
    try, stop(state.player); catch, end
  end
end