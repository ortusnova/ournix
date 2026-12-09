use crate::api::fetch_blueprint;
use crate::catalog::{Blueprint, Catalog};
use crate::disk::{detect_block_devices, resolve_disk_roles, BlockDevice};
use crate::generator::{render_flake_nix, GenerateConfig};
use crate::hardware::{match_hardware, scan_live_hardware, MatchedHardware};
use crate::installer::{run_install, InstallOptions};
use anyhow::Result;
use crossterm::{
    event::{self, Event, KeyCode, KeyEventKind},
    execute,
    terminal::{disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen},
};
use ratatui::{
    backend::Backend,
    layout::{Constraint, Direction, Layout},
    style::{Color, Modifier, Style},
    text::{Line, Span},
    widgets::{Block, Borders, List, ListItem, Paragraph, Wrap},
    Frame, Terminal,
};
use std::collections::HashMap;
use std::io;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Screen {
    Welcome,
    Hardware,
    ProfileAndArt,
    Disks,
    Identity,
    Review,
    Progress,
}

impl Screen {
    pub fn title(&self) -> &'static str {
        match self {
            Screen::Welcome => "1/7 Source (Blueprint or Local)",
            Screen::Hardware => "2/7 Hardware Scan & Quirks",
            Screen::ProfileAndArt => "3/7 Profile, WM, Shell & Theme",
            Screen::Disks => "4/7 Disk Roles & Layout",
            Screen::Identity => "5/7 Hostname, User & SSH",
            Screen::Review => "6/7 Review Generated Flake",
            Screen::Progress => "7/7 Installation Progress",
        }
    }

    pub fn next(&self) -> Self {
        match self {
            Screen::Welcome => Screen::Hardware,
            Screen::Hardware => Screen::ProfileAndArt,
            Screen::ProfileAndArt => Screen::Disks,
            Screen::Disks => Screen::Identity,
            Screen::Identity => Screen::Review,
            Screen::Review => Screen::Progress,
            Screen::Progress => Screen::Progress,
        }
    }

    pub fn prev(&self) -> Self {
        match self {
            Screen::Welcome => Screen::Welcome,
            Screen::Hardware => Screen::Welcome,
            Screen::ProfileAndArt => Screen::Hardware,
            Screen::Disks => Screen::ProfileAndArt,
            Screen::Identity => Screen::Disks,
            Screen::Review => Screen::Identity,
            Screen::Progress => Screen::Review,
        }
    }
}

pub struct WizardState {
    pub screen: Screen,
    pub catalog: Catalog,
    pub matched_hw: MatchedHardware,
    pub block_devices: Vec<BlockDevice>,
    pub blueprint: Blueprint,
    pub api_url: String,
    pub blueprint_code_input: String,
    pub status_msg: String,
    pub cursor: usize,
    pub hostname: String,
    pub username: String,
    pub password: String,
    pub ssh_key: String,
    pub resolved_disks: HashMap<String, String>,
    pub disk_error: Option<String>,
    pub install_logs: Vec<String>,
    pub install_done: bool,
    pub should_quit: bool,
    pub editing_field: usize,
}

impl WizardState {
    pub fn new(catalog: Catalog, api_url: String) -> Self {
        let facts = scan_live_hardware();
        let matched_hw = match_hardware(&catalog, &facts);
        let block_devices = detect_block_devices().unwrap_or_default();

        let mut blueprint = Blueprint::default();
        blueprint.platform = matched_hw.suggested_platform.clone();
        blueprint.machine = matched_hw.machine.clone();
        blueprint.quirks = matched_hw.auto_quirks.clone();
        blueprint.compute = matched_hw.suggested_compute.clone();

        let mut state = Self {
            screen: Screen::Welcome,
            catalog,
            matched_hw,
            block_devices,
            blueprint,
            api_url,
            blueprint_code_input: String::new(),
            status_msg: "Ready. Enter a Blueprint code or press Enter to compose locally.".to_string(),
            cursor: 0,
            hostname: "ournix-host".to_string(),
            username: "brian".to_string(),
            password: "changeme".to_string(),
            ssh_key: String::new(),
            resolved_disks: HashMap::new(),
            disk_error: None,
            install_logs: Vec::new(),
            install_done: false,
            should_quit: false,
            editing_field: 0,
        };
        state.recompute_disks();
        state
    }

    pub fn recompute_disks(&mut self) {
        if let Some(dl) = self.catalog.find_disk_layout(&self.blueprint.disk_layout) {
            match resolve_disk_roles(&dl.roles, &self.block_devices, &HashMap::new()) {
                Ok(map) => {
                    self.resolved_disks = map;
                    self.disk_error = None;
                }
                Err(e) => {
                    self.resolved_disks.clear();
                    self.disk_error = Some(e.to_string());
                }
            }
        }
    }

    pub fn generate_config(&self) -> GenerateConfig {
        GenerateConfig {
            hostname: self.hostname.clone(),
            username: self.username.clone(),
            password: self.password.clone(),
            ssh_keys: if self.ssh_key.trim().is_empty() {
                Vec::new()
            } else {
                vec![self.ssh_key.trim().to_string()]
            },
            ournix_flake_url: "path:/etc/ournix/flake".to_string(),
            blueprint: self.blueprint.clone(),
            disk_devices: self.resolved_disks.clone(),
            hardware: Some(self.matched_hw.clone()),
        }
    }

    pub fn handle_key(&mut self, code: KeyCode) {
        match code {
            KeyCode::Char('q') if self.screen != Screen::Welcome && self.screen != Screen::Identity => {
                self.should_quit = true;
                return;
            }
            KeyCode::Esc => {
                if self.screen == Screen::Welcome {
                    self.should_quit = true;
                } else {
                    self.screen = self.screen.prev();
                    self.cursor = 0;
                }
                return;
            }
            _ => {}
        }

        match self.screen {
            Screen::Welcome => match code {
                KeyCode::Enter => {
                    if !self.blueprint_code_input.trim().is_empty() {
                        match fetch_blueprint(&self.api_url, self.blueprint_code_input.trim()) {
                            Ok(mut bp) => {
                                if bp.machine.is_none() {
                                    bp.machine = self.matched_hw.machine.clone();
                                }
                                for q in &self.matched_hw.auto_quirks {
                                    if !bp.quirks.contains(q) {
                                        bp.quirks.push(q.clone());
                                    }
                                }
                                self.blueprint = bp;
                                self.recompute_disks();
                                self.status_msg = format!(
                                    "Loaded blueprint '{}'",
                                    self.blueprint.name
                                );
                                self.screen = self.screen.next();
                            }
                            Err(e) => {
                                self.status_msg = format!("Fetch error: {}", e);
                            }
                        }
                    } else {
                        self.screen = self.screen.next();
                    }
                    self.cursor = 0;
                }
                KeyCode::Backspace => {
                    self.blueprint_code_input.pop();
                }
                KeyCode::Char(c) => {
                    self.blueprint_code_input.push(c);
                }
                _ => {}
            },
            Screen::Hardware => match code {
                KeyCode::Enter | KeyCode::Tab => {
                    self.screen = self.screen.next();
                    self.cursor = 0;
                }
                KeyCode::Up => self.cursor = self.cursor.saturating_sub(1),
                KeyCode::Down => {
                    if !self.catalog.quirks.is_empty() {
                        self.cursor = (self.cursor + 1).min(self.catalog.quirks.len() - 1);
                    }
                }
                KeyCode::Char(' ') => {
                    if let Some(q) = self.catalog.quirks.get(self.cursor) {
                        if let Some(pos) = self.blueprint.quirks.iter().position(|id| id == &q.id) {
                            self.blueprint.quirks.remove(pos);
                        } else {
                            self.blueprint.quirks.push(q.id.clone());
                        }
                    }
                }
                _ => {}
            },
            Screen::ProfileAndArt => match code {
                KeyCode::Enter | KeyCode::Tab => {
                    self.screen = self.screen.next();
                    self.cursor = 0;
                }
                KeyCode::Up => self.cursor = self.cursor.saturating_sub(1),
                KeyCode::Down => {
                    let total = self.catalog.profiles.len()
                        + self.catalog.art.len()
                        + self.catalog.wms.len()
                        + self.catalog.shells.len()
                        + self.catalog.themes.len();
                    if total > 0 {
                        self.cursor = (self.cursor + 1).min(total - 1);
                    }
                }
                KeyCode::Char(' ') => {
                    let plen = self.catalog.profiles.len();
                    let alen = self.catalog.art.len();
                    let wlen = self.catalog.wms.len();
                    let slen = self.catalog.shells.len();
                    let idx = self.cursor;
                    if idx < plen {
                        let prof = &self.catalog.profiles[idx];
                        self.blueprint.profile = prof.id.clone();
                        if let Some(def_art) = &prof.default_art {
                            if let Some(a) = self.catalog.art.iter().find(|a| &a.id == def_art) {
                                self.blueprint.art = Some(a.id.clone());
                                self.blueprint.wm = a.wm.clone();
                                self.blueprint.shell = a.shell.clone();
                                self.blueprint.theme = a.theme.clone();
                            }
                        }
                    } else if idx < plen + alen {
                        if let Some(a) = self.catalog.art.get(idx - plen) {
                            self.blueprint.art = Some(a.id.clone());
                            self.blueprint.wm = a.wm.clone();
                            self.blueprint.shell = a.shell.clone();
                            self.blueprint.theme = a.theme.clone();
                        }
                    } else if idx < plen + alen + wlen {
                        if let Some(w) = self.catalog.wms.get(idx - plen - alen) {
                            self.blueprint.art = None;
                            self.blueprint.wm = Some(w.id.clone());
                            let cur_shell = self.blueprint.shell.as_deref().unwrap_or("terminal-tmux-zsh");
                            let compat = self
                                .catalog
                                .shells
                                .iter()
                                .find(|s| s.id == cur_shell)
                                .map(|s| self.catalog.is_shell_compatible(s, &w.id))
                                .unwrap_or(false);
                            if !compat {
                                if let Some(first) = self
                                    .catalog
                                    .shells
                                    .iter()
                                    .find(|s| self.catalog.is_shell_compatible(s, &w.id))
                                {
                                    self.blueprint.shell = Some(first.id.clone());
                                }
                            }
                        }
                    } else if idx < plen + alen + wlen + slen {
                        if let Some(sh) = self.catalog.shells.get(idx - plen - alen - wlen) {
                            self.blueprint.shell = Some(sh.id.clone());
                        }
                    } else if let Some(th) = self.catalog.themes.get(idx - plen - alen - wlen - slen) {
                        self.blueprint.tier1_theme = None;
                        self.blueprint.theme = Some(th.id.clone());
                    }
                }
                _ => {}
            },
            Screen::Disks => match code {
                KeyCode::Enter | KeyCode::Tab => {
                    self.screen = self.screen.next();
                    self.cursor = 0;
                }
                KeyCode::Up => self.cursor = self.cursor.saturating_sub(1),
                KeyCode::Down => {
                    if !self.catalog.disk_layouts.is_empty() {
                        self.cursor = (self.cursor + 1).min(self.catalog.disk_layouts.len() - 1);
                    }
                }
                KeyCode::Char(' ') => {
                    if let Some(dl) = self.catalog.disk_layouts.get(self.cursor) {
                        self.blueprint.disk_layout = dl.id.clone();
                        self.recompute_disks();
                    }
                }
                _ => {}
            },
            Screen::Identity => match code {
                KeyCode::Tab => {
                    self.editing_field = (self.editing_field + 1) % 3;
                }
                KeyCode::Enter => {
                    self.screen = self.screen.next();
                }
                KeyCode::Backspace => match self.editing_field {
                    0 => { self.hostname.pop(); }
                    1 => { self.username.pop(); }
                    _ => { self.ssh_key.pop(); }
                },
                KeyCode::Char(c) => match self.editing_field {
                    0 => self.hostname.push(c),
                    1 => self.username.push(c),
                    _ => self.ssh_key.push(c),
                },
                _ => {}
            },
            Screen::Review => match code {
                KeyCode::Enter => {
                    self.screen = Screen::Progress;
                    let cfg = self.generate_config();
                    let opts = InstallOptions::default();
                    let mut logs = Vec::new();
                    let res = run_install(&cfg, &opts, |line| logs.push(line.to_string()));
                    if let Err(e) = res {
                        logs.push(format!("ERROR: {}", e));
                    }
                    self.install_logs = logs;
                    self.install_done = true;
                }
                _ => {}
            },
            Screen::Progress => match code {
                KeyCode::Enter | KeyCode::Char('q') => {
                    self.should_quit = true;
                }
                _ => {}
            },
        }
    }
}

pub fn draw_ui(f: &mut Frame, state: &WizardState) {
    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(3),
            Constraint::Min(10),
            Constraint::Length(3),
        ])
        .split(f.area());

    let header = Paragraph::new(Line::from(vec![
        Span::styled(
            " OURNIX INSTALLER ",
            Style::default()
                .fg(Color::Black)
                .bg(Color::Cyan)
                .add_modifier(Modifier::BOLD),
        ),
        Span::raw("  "),
        Span::styled(
            state.screen.title(),
            Style::default().fg(Color::White).add_modifier(Modifier::BOLD),
        ),
    ]))
    .block(Block::default().borders(Borders::ALL));
    f.render_widget(header, chunks[0]);

    match state.screen {
        Screen::Welcome => {
            let text = vec![
                Line::from("Welcome to Ournix — Modular Multi-Axis NixOS Builder."),
                Line::from(""),
                Line::from(format!("API Endpoint: {}", state.api_url)),
                Line::from(format!(
                    "Blueprint Short Code (leave empty to compose locally): [{}]",
                    state.blueprint_code_input
                )),
                Line::from(""),
                Line::from(Span::styled(
                    &state.status_msg,
                    Style::default().fg(Color::Yellow),
                )),
            ];
            let p = Paragraph::new(text)
                .block(Block::default().title("Blueprint Source").borders(Borders::ALL))
                .wrap(Wrap { trim: false });
            f.render_widget(p, chunks[1]);
        }
        Screen::Hardware => {
            let mut items: Vec<ListItem> = Vec::new();
            items.push(ListItem::new(format!(
                "Arch: {} | Platform: {} ({}) | Machine: {}",
                state.matched_hw.facts.arch,
                state.blueprint.platform,
                state.matched_hw.platform_family,
                state.blueprint.machine.as_deref().unwrap_or("(generic)")
            )));
            items.push(ListItem::new(format!(
                "DMI: {} / {}",
                state.matched_hw.facts.dmi.sys_vendor,
                state.matched_hw.facts.dmi.product_name,
            )));
            items.push(ListItem::new("--- Quirks (Space to toggle) ---"));
            for (idx, q) in state.catalog.quirks.iter().enumerate() {
                let checked = state.blueprint.quirks.contains(&q.id);
                let mark = if checked { "[x]" } else { "[ ]" };
                let style = if idx == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(ListItem::new(format!(
                    "{} {} ({}) — {}",
                    mark, q.id, q.safety, q.name
                )).style(style));
            }
            let list = List::new(items)
                .block(Block::default().title("Detected Hardware & Quirks").borders(Borders::ALL));
            f.render_widget(list, chunks[1]);
        }
        Screen::ProfileAndArt => {
            let mut items = Vec::new();
            let validation = state.catalog.validate_blueprint(&state.blueprint);
            let active_wm = validation.effective_wm.as_deref().unwrap_or("none");
            let active_shell = validation.effective_shell.as_deref().unwrap_or("terminal-tmux-zsh");
            let active_theme = validation.effective_theme.as_deref().unwrap_or("midnight-breeze");

            let mut offset = 0;
            for p in &state.catalog.profiles {
                let sel = if state.blueprint.profile == p.id { "(*)" } else { "( )" };
                let style = if offset == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(ListItem::new(format!("{} Profile: {} — {}", sel, p.id, p.name)).style(style));
                offset += 1;
            }
            for a in &state.catalog.art {
                let sel = if state.blueprint.art.as_deref() == Some(&a.id) { "(*)" } else { "( )" };
                let style = if offset == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(
                    ListItem::new(format!(
                        "{} Art Showcase: {} [{} + {} + {}]",
                        sel,
                        a.id,
                        a.wm.as_deref().unwrap_or(&a.desktop),
                        a.shell.as_deref().unwrap_or("-"),
                        a.theme.as_deref().unwrap_or("-")
                    ))
                    .style(style),
                );
                offset += 1;
            }
            for w in &state.catalog.wms {
                let sel = if active_wm == w.id { "(*)" } else { "( )" };
                let style = if offset == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(ListItem::new(format!("{} WM: {} — {}", sel, w.id, w.name)).style(style));
                offset += 1;
            }
            for sh in &state.catalog.shells {
                let sel = if active_shell == sh.id { "(*)" } else { "( )" };
                let compat = if state.catalog.is_shell_compatible(sh, active_wm) {
                    "ok"
                } else {
                    "incompatible"
                };
                let style = if offset == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(
                    ListItem::new(format!("{} Shell: {} [{}] — {}", sel, sh.id, compat, sh.name))
                        .style(style),
                );
                offset += 1;
            }
            for th in &state.catalog.themes {
                let sel = if active_theme == th.id { "(*)" } else { "( )" };
                let style = if offset == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                items.push(
                    ListItem::new(format!("{} Theme: {} ({}) — {}", sel, th.id, th.polarity, th.name))
                        .style(style),
                );
                offset += 1;
            }
            let list = List::new(items)
                .block(Block::default().title("Profile, Art Showcases & Composable WM/Shell/Theme (Space to select)").borders(Borders::ALL));
            f.render_widget(list, chunks[1]);
        }
        Screen::Disks => {
            let mut lines = vec![
                Line::from(format!("Detected block devices: {}", state.block_devices.len())),
            ];
            for (idx, dl) in state.catalog.disk_layouts.iter().enumerate() {
                let sel = if state.blueprint.disk_layout == dl.id { "(*)" } else { "( )" };
                let style = if idx == state.cursor {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                };
                lines.push(Line::from(Span::styled(
                    format!("{} {} — {}", sel, dl.id, dl.name),
                    style,
                )));
            }
            lines.push(Line::from(""));
            if let Some(err) = &state.disk_error {
                lines.push(Line::from(Span::styled(
                    format!("Disk resolution error: {}", err),
                    Style::default().fg(Color::Red),
                )));
            } else {
                for (role, path) in &state.resolved_disks {
                    lines.push(Line::from(Span::styled(
                        format!("Resolved role '{}' -> {}", role, path),
                        Style::default().fg(Color::Green),
                    )));
                }
            }
            let p = Paragraph::new(lines)
                .block(Block::default().title("Disk Layout & Role Resolution").borders(Borders::ALL));
            f.render_widget(p, chunks[1]);
        }
        Screen::Identity => {
            let field_style = |i: usize| {
                if state.editing_field == i {
                    Style::default().fg(Color::Cyan).add_modifier(Modifier::BOLD)
                } else {
                    Style::default()
                }
            };
            let lines = vec![
                Line::from(Span::styled(format!("Hostname: {}", state.hostname), field_style(0))),
                Line::from(Span::styled(format!("Username: {}", state.username), field_style(1))),
                Line::from(Span::styled(format!("SSH Key:  {}", state.ssh_key), field_style(2))),
                Line::from(""),
                Line::from("Press Tab to switch fields, Enter to preview flake.nix."),
            ];
            let p = Paragraph::new(lines)
                .block(Block::default().title("System Identity").borders(Borders::ALL));
            f.render_widget(p, chunks[1]);
        }
        Screen::Review => {
            let validation = state.catalog.validate_blueprint(&state.blueprint);
            let flake_preview = render_flake_nix(&state.generate_config());
            let mut text = format!(
                "Cache Policy: {} | Errors: {}\n\n{}",
                validation.cache_policy.as_str(),
                if validation.errors.is_empty() {
                    "none".to_string()
                } else {
                    validation.errors.join("; ")
                },
                flake_preview
            );
            if text.len() > 4000 {
                text.truncate(4000);
            }
            let p = Paragraph::new(text)
                .block(Block::default().title("Generated /mnt/etc/nixos/flake.nix").borders(Borders::ALL))
                .wrap(Wrap { trim: false });
            f.render_widget(p, chunks[1]);
        }
        Screen::Progress => {
            let lines: Vec<Line> = state
                .install_logs
                .iter()
                .map(|l| Line::from(l.as_str()))
                .collect();
            let p = Paragraph::new(lines)
                .block(Block::default().title("Install Log").borders(Borders::ALL))
                .wrap(Wrap { trim: false });
            f.render_widget(p, chunks[1]);
        }
    }

    let footer = Paragraph::new("Enter: Next/Confirm | Space: Toggle | Esc: Back | q: Quit")
        .block(Block::default().borders(Borders::ALL));
    f.render_widget(footer, chunks[2]);
}

pub fn run_tui(catalog: Catalog, api_url: String) -> Result<()> {
    enable_raw_mode()?;
    let mut stdout = io::stdout();
    execute!(stdout, EnterAlternateScreen)?;
    let backend = ratatui::backend::CrosstermBackend::new(stdout);
    let mut terminal = Terminal::new(backend)?;

    let res = run_tui_loop(&mut terminal, WizardState::new(catalog, api_url));

    disable_raw_mode()?;
    execute!(terminal.backend_mut(), LeaveAlternateScreen)?;
    terminal.show_cursor()?;
    res
}

fn run_tui_loop<B: Backend>(terminal: &mut Terminal<B>, mut state: WizardState) -> Result<()> {
    loop {
        terminal.draw(|f| draw_ui(f, &state))?;
        if state.should_quit {
            break;
        }
        if let Event::Key(key) = event::read()? {
            if key.kind == KeyEventKind::Press {
                state.handle_key(key.code);
            }
        }
    }
    Ok(())
}
