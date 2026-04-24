use clap::{
    Parser,
    builder::styling::{AnsiColor, Effects, Styles},
};
use derive_typst_intoval::{IntoDict, IntoValue};
use escpos::printer::Printer;
use escpos::printer_options::PrinterOptions;
use escpos::utils::*;
use escpos::{driver::*, errors::Result};
use std::{env, fs};
use typst::foundations::{Dict, IntoValue};
use typst::layout::Abs;
use typst_as_lib::TypstEngine;
use typst_as_lib::typst_kit_options::TypstKitFontOptions;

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
    ticket_type: String,

    /// The title of the ticket.
    title: String,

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

    /// The ip address of the escpos printer.
    #[arg(short, long)]
    ip_addr: String,

    /// The network port of the escpos printer.
    #[arg(short, long, default_value_t = 9100)]
    port: u16,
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
    revision: u16,
}

// Implement Into<Dict> manually, so we can just pass the struct
// to the compile function.
impl From<TicketInput> for Dict {
    fn from(value: TicketInput) -> Self {
        value.into_dict()
    }
}

fn generate_ticket_png(ticket_input: TicketInput) -> Vec<u8> {
    let template = TypstEngine::builder()
        .main_file(TYPST_TEMPLATE_FILE)
        .search_fonts_with(TypstKitFontOptions::default().include_system_fonts(false))
        .build();

    let doc = template
        .compile_with_input(ticket_input)
        .output
        .expect("typst::compile() returned an error!");

    typst_render::render_merged(&doc, 3.0, Abs::pt(0.0), Default::default())
        .encode_png()
        .expect("Could not generate png.")
}

// **========================================**
// ||          <<<<< PRINTING >>>>>          ||
// **========================================**

fn print_ticket(printer_ip: &str, printer_port: u16, ticket_img: Vec<u8>) -> Result<()> {
    let driver = NetworkDriver::open(printer_ip, printer_port, None)?;

    let mut printer = Printer::new(driver, Protocol::default(), Some(PrinterOptions::default()));

    printer
        .debug_mode(Some(DebugMode::Hex))
        .init()?
        .bit_image_from_bytes_option(
            ticket_img.as_slice(),
            BitImageOption::new(Some(560), None, BitImageSize::Normal)?,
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

    // Generate the directory which will store configuration for this app.
    let config_path: Option<std::path::PathBuf> = match env::home_dir() {
        Some(home_path) => {
            let path = std::path::Path::new(&home_path).join(".config/ticket");

            if let Ok(path_exists) = fs::exists(&path) {
                if path_exists {
                    Some(path)
                } else {
                    match fs::create_dir(&path) {
                        Ok(_) => Some(path),
                        Err(_) => None,
                    }
                }
            } else {
                None
            }
        }
        None => None,
    };

    // Convert the cli args into a ticket input.
    let ticket_input = TicketInput {
        ticket_type: args.ticket_type,
        title: Some(args.title),
        sub_title: args.sub_title,
        due_date_str: args.due_date,
        due_time_str: args.due_time,
        extra_content: args.content,
        revision: args.revision,
    };

    match config_path {
        Some(path) => println!("Config dir: {}", path.display()),
        None => println!("Failed to resolve config path."),
    }

    let ticket_img = generate_ticket_png(ticket_input);

    print_ticket(args.ip_addr.as_str(), args.port, ticket_img)?;

    Ok(())
}
