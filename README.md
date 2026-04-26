# Ticket

Ticket is a CLI tool for generating and printing todo-style tickets to an escpos
printer (receipt printer).

# Ticket Generation & Usage

A typical ticket will look something like this:

<p align="center">
  <img src="assets/example_tickets/basic.png" width="400" alt="Ticket">
</p>

The `TICKET_TYPE` and `TITLE` are set via the first two arguments that come
after `ticket` and all other fields are set with flags. For instance, this
ticket was generated with the command:

```bash
ticket "ticket type" "Title" -d 2026-04-26 -t 12:34 -s "Subtitle"
```

### Ticket Type

The ticket type gets rendered nice and big right at the top. This is what lets
you put tickets into different categories. The ticket type could be `TODO`,
`IDEA`, `SHOPPING LIST`, `CHORE`, or could even be the names of your kids.

The `TICKET_TYPE` will always get rendered as all uppercase. If excluded, it
will simply default to `TICKET` (but that's kind of a boring ticket).

The font size of the ticket type is adaptive based on how long the ticket type
is. For example:

<div style="display: flex; gap: 6%; justify-content: center;">
  <img src="assets/example_tickets/short_ticket_type.png" width="35%" alt="Short ticket type" />
  <img src="assets/example_tickets/long_ticket_type.png" width="35%" alt="Long ticket type" />
</div>

\
This allows for the size of the ticket type to be as large as possible for short
types, while still allowing longer types to fit on the page. If the type is
really long, at a certain point it will still line wrap to fit, rather than
becoming so small that it is unreadable.

### Title

The title is the second argument passed to the command. Just like the ticket
type, the title font will scale slightly to allow longer titles to fit better,
but still allow short titles to be a little bit bigger and easier to see.
However, the range of font sizes is much smaller, so the effect is only subtle.
Unlike the ticket type, the title is case-sensitive. While all letters will be
written using their uppercase form, when you pass a capital letter, it will be
displayed larger than the lowercase letters.

### Extra Content

The third positional argument is for extra content for the ticket. While for
most tickets this won't be needed, it allows you to add any additional
information or notes relevant to the ticket.

With the command
`ticket "Ticket" "With Content" "Here is a little bit of extra information."` we
get the ticket:

<p align="center">
  <img src="assets/example_tickets/extra_content.png" width="300" alt="Extra Content Ticket">
</p>

In addition, the content is evaluated as _Typst_ markdown, so you can generate
rich styled extra content and are not limited to just basic text.

With the command

```sh
ticket "Ticket" \
    "With Content" \
    "Here is the extra *content*. \ \ Here is a #text(size: 1.7em, [BIG]) list: \ #list([One], [Two], [Three]) \ Here is some math: $ a^(phi(n)) equiv 1 (mod n) $"
```

we get:

<p align="center">
  <img src="assets/example_tickets/rich_extra_content.png" width="300" alt="Extra Content Ticket">
</p>

### Subtitle

Tickets can also be adorned by a subtitle. This title falls below the main title
and, just like the ticket type and main title, will subtly adjust its font size
based on how long the text is that you pass it.

To add a subtitle, use the `--subtitle` of `-s` flags.

### Due Date & Time

For tickets that have to be completed by a certain date and/or time, ticket
supports adding these fields by passing an ISO formatted date or time, and it
will format it into a readable format. You can choose to add either just the
date or time, or both, and ticket will add them to the ticket, one on top of the
other.

#### Format

**Date:** The date follows the ISO formatting standard and is parsed as
`YYYY-MM-DD`.\
**Time:** The time is formatted as `HH:MM` and is parsed as 24 hour time.

| Date                                                                                                            | Time                                                                                                            | Date & Time                                                                                                                       |
| --------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| <pre>ticket "ticket" \\<br>&nbsp "Just Date" \\<br>&nbsp --due-date 2026-04-26</pre>                            | <pre>ticket "ticket" \\<br>&nbsp "Just Time" \\<br>&nbsp --due-time 12:34</pre>                                 | <pre>ticket "ticket" \\<br>&nbsp "Date & Time" \\<br>&nbsp --due-date 2026-04-26 \\<br>&nbsp --due-time 12:34</pre>               |
| <p align="center"><img src="assets/example_tickets/due_date.png" width="230" alt="Due Date Example Ticket"></p> | <p align="center"><img src="assets/example_tickets/due_time.png" width="230" alt="Due Time Example Ticket"></p> | <p align="center"><img src="assets/example_tickets/due_date_and_time.png" width="230" alt="Due Date and Time Example Ticket"></p> |

### Revision

Revisions are a way to easily update a ticket with new information, without
trying to play spot the difference and keep track of which version is the most
up-to-date.

For example, say you're a student, and you have an assignment due at midnight on
Friday. You printed of an appropriate ticket, and it's pinned to your cork
board. Then, your instructor grants an extension for the assignment to the
Sunday. You print off the new ticket with the updated time but this time with
the `--revision 2` option. This helps you keep track of when a ticket _changes_
compared to when it is simply a new ticket.

Of course, this is a rather simple example. But when you have many tickets, some
changing their due dates forward, some backward, or if you are printing the
ticket off for someone else (such as chores for your kids), revisions can help
differentiate the _new_ tickets from those just getting _updated_.

For the homework example, we might get the following:

<div style="display: flex; gap: 5px; justify-content: center;">
  <img src="assets/example_tickets/homework_rev1.png" width="35%" alt="Homework Revision 1 Ticket" />
  <div class="autofit-text"><p><font size="7"><strong>→</strong></font></p></div>
  <img src="assets/example_tickets/homework_rev2.png" width="35%" alt="Homework Revision 2 Ticket" />
</div>

\
The commands for these tickets, respectively, are:

```sh
ticket "Homework" "Math" -s "Mr. Smith" -d 2026-04-24 -t 23:59
```

and

```sh
ticket "Homework" "Math" -s "Mr. Smith" -d 2026-04-26 -t 23:59 --revision 2
```

<!-- <div style="display: flex; gap: 6%; justify-content: center;"> -->
<!--   <img src="assets/example_tickets/short_title.png" width="35%" alt="Short ticket title" /> -->
<!--   <img src="assets/example_tickets/long_title.png" width="35%" alt="Long ticket title" /> -->
<!-- </div> -->
<!---->
<!-- <p align="center"> -->
<!--   <img src="assets/example_tickets/full.png" width="400" alt="Full Ticket"> -->
<!-- </p> -->

### More

You can get the full usage details for ticket by running `ticket --help`.

# Installation

## Build from Source

```sh
git clone https://codeberg.org/isaacST08/ticket
cd ticket
cargo install
```

## NixOS

1. Add ticket to your `flake.nix` inputs:

   ```nix
   # flake.nix
   {
       inputs = {
           ticket.url = "git+https://codeberg.org/isaacST08/ticket";
       };
   }
   ```

2. Add the ticket home manager module to your NixOS configuration flake output:

   ```nix
   # flake.nix
   {
       outputs = { nixpkgs, ... } @ inputs: {
           nixosConfigurations.default = nixpkgs.lib.nixosSystem {
               modules = [
                   inputs.home-manager.nixosModules.home-manager
                   {
                       home-manager = {
                           sharedModules = [
                               # Adding ticket to the sharedModules list inside of
                               # your home manager module is the important part.
                               inputs.ticket.homeManagerModules.default
                           ];
                       };
                   }
               ];
           };
       };
   }
   ```

3. Enable ticket in your `home.nix` file and configure your printer:

   ```nix
   # home.nix
   {
     lib,
     pkgs,
     config,
     ...
   }: {
     programs.ticket = {
       enable = true;
       settings = {
         # The network IP address of the printer.
         ip_addr = "192.168.0.123";

         # The network port of the printer.
         port = 9100;

         # In most cases this is the printing width of your printer times 8.
         # Most receipt printers are 80mm with a 72mm printing width, so 576
         # is a good starting point.
         width = 576; # 8 * 72mm
       };
     };
   }
   ```

# Configuration

Ticket stores its configuration at `~/.config/ticket/config.toml`.

Currently, ticket only stores 3 values:

1. The IP address of the printer.
2. The network port of the printer.
3. The printable width of the printer.

When you first run ticket you must supply it with at minimum the IP address of
the printer you wish to print to using the `--ip-addr` option. During this first
run, ticket will save this value to its config file. For every subsequent run,
unless explicitly set using `--ip-addr`, ticket will use the value saved in its
config. You can also set values for the printers network port and printable
width using the options `--port` and `--width` respectively, however if omitted,
the default values of `9100` and `576` (a common width for 80mm printers).

The first time ticket sees a new config parameter, it will stop using the
default, save the new value to its config file, and use that going forward. Once
a config parameter has been set, ticket will not automatically save any new
values. In order to update the config parameter, you must either edit the config
file manually, or use the flag `--set-config`.

# Contributing

Contributions are welcome, but there is a hard no-AI policy. If you did not
write it yourself, don't open the PR.
