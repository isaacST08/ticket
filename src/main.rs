use clap::{
    CommandFactory, Parser,
    builder::styling::{AnsiColor, Effects, Styles},
};
use clap_complete::{Shell, generate};
use derive_typst_intoval::{IntoDict, IntoValue};
use escpos::{
    driver::*, errors::Result, printer::Printer, printer_options::PrinterOptions, utils::*,
};
use qrcode::QrCode;
use serde::{Deserialize, Serialize};
use std::{env, fs, path, process};
use typst::{
    foundations::{Dict, IntoValue},
    layout::Abs,
};
use typst_as_lib::{TypstEngine, typst_kit_options::TypstKitFontOptions};

static CONFIG_FILE_NAME: &str = "config.toml";
static CONFIG_HOME_DIR: &str = ".config/ticket";
static DEFAULT_PORT: u16 = 9100;
static DEFAULT_WIDTH: u32 = 576; // 8 * 72mm
static TYPST_TEMPLATE_FILE: &str = include_str!("./ticket.typ");

// **===================================**
// ||          <<<<< CLI >>>>>          ||
// **===================================**

fn get_styles() -> Styles {
    Styles::styled()
        .header(AnsiColor::Yellow.on_default().effects(Effects::BOLD))
        .usage(AnsiColor::Green.on_default().effects(Effects::BOLD))
        .literal(AnsiColor::Green.on_default().effects(Effects::BOLD))
        .placeholder(AnsiColor::Green.on_default())
        .error(AnsiColor::Red.on_default().effects(Effects::BOLD))
        .valid(AnsiColor::Green.on_default().effects(Effects::BOLD))
        .invalid(AnsiColor::Yellow.on_default().effects(Effects::BOLD))
}

/// Program to print tickets to a escpos printer.
#[derive(Parser, Debug)]
#[command(version, about, long_about = None)]
#[command(styles = get_styles())]
struct Args {
    /// The type of the ticket.
    #[arg(default_value = "Ticket")]
    ticket_type: String,

    /// The title of the ticket.
    title: Option<String>,

    /// Extra content for the ticket, rendered in typst markdown.
    content: Option<String>,

    /// The subtitle of the ticket.
    #[arg(short, long)]
    sub_title: Option<String>,

    /// The date the ticket is due.
    #[arg(short = 'd', long)]
    due_date: Option<String>,

    /// The time the ticket is due.
    #[arg(short = 't', long)]
    due_time: Option<String>,

    /// The revision of the ticket.
    #[arg(short, long, default_value_t = 1)]
    revision: u16,

    /// A unique id to give the ticket.
    #[arg(short, long)]
    uid: Option<String>,

    /// The size in milli-pixels for each bit of the uid code.
    #[arg(short = 'b', long, default_value_t = 4800)]
    uid_bit_size: u32,

    /// The ip address of the escpos printer.
    #[arg(short, long)]
    ip_addr: Option<String>,

    /// The network port of the escpos printer.
    #[arg(short, long)]
    port: Option<u16>,

    /// The width that the printer can print.
    #[arg(long)]
    width: Option<u32>,

    /// The scale that tickets will be printed at. Effects elements, not width.
    #[arg(long, default_value_t = 1.0)]
    scale: f32,

    /// Override the existing config values currently saved with the new ones passed.
    #[arg(long, default_value_t = false, action = clap::ArgAction::SetTrue)]
    set_config: bool,

    /// Don't print the ticket after it has been generated.
    #[arg(long, default_value_t = false, action = clap::ArgAction::SetTrue)]
    dont_print: bool,

    /// Optional path to save the generated ticket to as a PNG.
    #[arg(short, long)]
    output: Option<String>,

    /// Generate shell completions
    #[arg(long)]
    completions: Option<Shell>,

    /// The command to generate the completion for. Useful for making aliases.
    #[arg(long, default_value = "ticket")]
    completions_cmd: String,
}

// **======================================**
// ||          <<<<< CONFIG >>>>>          ||
// **======================================**

#[derive(Serialize, Deserialize, Default)]
struct Config {
    ip_addr: Option<String>,
    port: Option<u16>,
    width: Option<u32>,
}

impl Clone for Config {
    fn clone(&self) -> Config {
        Config {
            ip_addr: self.ip_addr.clone(),
            port: self.port,
            width: self.width,
        }
    }
}

fn get_config_path() -> Option<path::PathBuf> {
    // Try to get the user's home path, otherwise return None.
    let home_path = env::home_dir()?;

    // Construct the config path.
    let config_path = path::Path::new(&home_path).join(CONFIG_HOME_DIR);

    if let Ok(config_path_exists) = fs::exists(&config_path) {
        if !config_path_exists && fs::create_dir(&config_path).is_err() {
            return None;
        }
    } else {
        return None;
    }

    Some(config_path)
}

fn get_file_config() -> Config {
    if let Some(config_path) = get_config_path() {
        let config_file_path = path::Path::new(&config_path).join(CONFIG_FILE_NAME);

        // if fs::exists(&config_file_path).unwrap_or(false) {
        if let Ok(config_file_content) = fs::read_to_string(config_file_path) {
            toml::from_str(&config_file_content).unwrap_or(Config::default())
        } else {
            Config::default()
        }
    } else {
        Config::default()
    }
}

fn get_working_config(args: &Args) -> Config {
    let file_config = get_file_config();

    Config {
        ip_addr: args.ip_addr.clone().or(file_config.ip_addr),
        port: Some(
            args.port
                .unwrap_or(file_config.port.unwrap_or(DEFAULT_PORT)),
        ),
        width: Some(
            args.width
                .unwrap_or(file_config.width.unwrap_or(DEFAULT_WIDTH)),
        ),
    }
}

fn write_config(args: &Args) -> bool {
    // Get the config that is currently saved.
    let current_config = get_file_config();

    // Update the config using either the args or existing config as the base.
    let updated_config: Config = if args.set_config {
        Config {
            ip_addr: args.ip_addr.clone().or(current_config.ip_addr),
            port: args.port.or(current_config.port),
            width: args.width.or(current_config.width),
        }
    } else {
        Config {
            ip_addr: current_config.ip_addr.or(args.ip_addr.clone()),
            port: current_config.port.or(args.port),
            width: current_config.width.or(args.width),
        }
    };

    // Write the new config file and return the result of the operation.
    if let Some(config_path) = get_config_path()
        && let Ok(toml_config) = toml::to_string(&updated_config)
    {
        fs::write(config_path.join(CONFIG_FILE_NAME), toml_config).is_ok()
    } else {
        false
    }
}

// **========================================**
// ||          <<<<< BARCODES >>>>>          ||
// **========================================**

fn generate_qr_code(data: Option<String>) -> Option<Vec<Vec<bool>>> {
    if let Some(data_str) = data
        && let Ok(code) = QrCode::new(data_str.as_bytes())
    {
        let code_colors = code.to_colors();
        let width = code.width();

        let mut binary_code: Vec<Vec<bool>> = Vec::new();

        for y in 0..width {
            let mut row: Vec<bool> = Vec::new();
            for x in 0..width {
                if let Some(c) = code_colors.get(y * width + x) {
                    row.push(c.select(true, false));
                }
            }
            binary_code.push(row);
        }

        Some(binary_code)
    } else {
        None
    }
}

// **======================================**
// ||          <<<<< TICKET >>>>>          ||
// **======================================**

#[derive(Debug, Clone, Default, IntoValue, IntoDict)]
struct TicketInput {
    ticket_type: String,
    title: Option<String>,
    sub_title: Option<String>,
    due_date_str: Option<String>,
    due_time_str: Option<String>,
    extra_content: Option<String>,
    uid_binary_code: Option<Vec<Vec<bool>>>,
    uid_bit_size: Option<u32>,
    revision: u16,
    width: Option<u32>,
}

// Implement Into<Dict> manually, so we can just pass the struct
// to the compile function.
impl From<TicketInput> for Dict {
    fn from(value: TicketInput) -> Self {
        value.into_dict()
    }
}

fn generate_ticket_png(ticket_input: TicketInput, scale: f32) -> Vec<u8> {
    let template = TypstEngine::builder()
        .main_file(TYPST_TEMPLATE_FILE)
        .search_fonts_with(TypstKitFontOptions::default().include_system_fonts(false))
        .build();

    let doc = template
        .compile_with_input(ticket_input)
        .output
        .expect("typst::compile() returned an error!");

    typst_render::render_merged(&doc, scale, Abs::pt(0.0), Default::default())
        .encode_png()
        .expect("Could not generate png.")
}

// **========================================**
// ||          <<<<< PRINTING >>>>>          ||
// **========================================**

fn print_ticket(printer_ip: &str, printer_port: u16, ticket_img: &Vec<u8>) -> Result<()> {
    let driver = NetworkDriver::open(printer_ip, printer_port, None)?;

    let mut printer = Printer::new(driver, Protocol::default(), Some(PrinterOptions::default()));

    printer
        .debug_mode(Some(DebugMode::Hex))
        .init()?
        .bit_image_from_bytes_option(
            ticket_img.as_slice(),
            BitImageOption::new(None, None, BitImageSize::Normal)?,
        )?
        .feed()?
        .print_cut()?;

    Ok(())
}

// **====================================**
// ||          <<<<< MAIN >>>>>          ||
// **====================================**

fn main() -> Result<()> {
    let args = Args::parse();

    // Shell completions.
    if let Some(shell) = args.completions {
        let mut cmd = Args::command();
        generate(
            shell,
            &mut cmd,
            args.completions_cmd,
            &mut std::io::stdout(),
        );
        process::exit(0);
    }

    // Get the ip address, port, and printer width either from the args or
    let (ip_addr, port, width) = {
        let config = get_working_config(&args);

        let port = config.port.unwrap_or(DEFAULT_PORT);
        let width = config.width.unwrap_or(DEFAULT_WIDTH);

        let ip_addr = config.ip_addr.unwrap_or_else(|| {
            Args::command().error(
                clap::error::ErrorKind::MissingRequiredArgument,
                format!(
                    "The '--ip-addr' argument is required if a defualt is not set in '~/{}/{}'.",
                    CONFIG_HOME_DIR, CONFIG_FILE_NAME
                ),
            ).exit();
        });

        (ip_addr, port, width)
    };

    // Update the values saved in the configuration file.
    write_config(&args);

    // Convert the cli args into a ticket input.
    let ticket_input = TicketInput {
        ticket_type: args.ticket_type,
        title: args.title,
        sub_title: args.sub_title,
        due_date_str: args.due_date,
        due_time_str: args.due_time,
        extra_content: args.content,
        uid_binary_code: generate_qr_code(args.uid),
        uid_bit_size: Some(args.uid_bit_size),
        revision: args.revision,
        width: Some((width as f32 / args.scale).floor() as u32),
    };

    // Generate the ticket.
    let ticket_img = generate_ticket_png(ticket_input, args.scale);

    // Print the ticket.
    if !args.dont_print {
        print_ticket(ip_addr.as_str(), port, &ticket_img)?;
    }

    // If an output file path was set, save the image of the generated ticket there.
    if let Some(output_file_path_str) = args.output
        && let Err(e) = fs::write(output_file_path_str, &ticket_img)
    {
        println!("Error: Failed to write ticket image to file.\nCause: {e}");
    }

    Ok(())
}
