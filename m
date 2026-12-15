From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH v4 0/4] cmd: button: add live monitor subcommand
Date: Tue, 15 Dec 2026 01:43:08 +0100
Message-Id: <20261215-b4-button-live-monitor-v4-0-c525e7dfac94@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOywrCMBAF0F+RrB3Jy0Rd+R/iIq/qiG0kqUGR/
 rupIgja5YU7586D5JAwZLKZPUgKBTPGrgY5nxF3NN0hAPqaCadcMUo5WAn22vexgzOWAG3ssI8
 JVtpy7VdKOqtIPb6k0ODtBe/275yv9hRcP2pj44i5Ht5fy4WNvc+ImBopDBgow9dCBs0a67eXF
 GurNXheuNiScanwL4vRSYsDBUplI7WRRlv21xLf1vRfolpiqYSVXjjnmx9rGIYnz+hcXGsBAAA
 =
X-Change-ID: 20261002-b4-button-live-monitor-87b27d864cb6
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, David Heidelberg <david@ixit.cz>, 
 Simon Glass <sjg@chromium.org>, Petr Hodina <petr.hodina@protonmail.com>, 
 Marek Vasut <marek.vasut+renesas@mailbox.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797295391; l=2458;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=5gfaFLEg3umq5/XC0IfpcyRhoosbdbGBdgfAR0ilS6k=;
 b=haEEAh6mojXM8PGUHk80PoUFdYED0PTH47sAqrJOcvJr+1ft2ccr4u2cEGW0jNEAVQzXv3fRC
 jhhL+Kf38xqBZ8BX6CWPesd6Fe6jzEVioPPVtN4+DcLSezGZvDyPSLX
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

'button list' prints the state of the buttons once and exits, which makes it
awkward to check a button mapping on a phone. Add 'button monitor
[timeout_ms]', which redraws the state of all buttons every 100ms until
the timeout expires (default 5000ms, 0 for none) or Ctrl-C is pressed.

Patch 1 moves the state printing into a helper shared with 'button list',
patch 2 adds the subcommand, patch 3 documents it and patch 4 tests it.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Changes in v4:
- Mention in the docs that the console needs ANSI support, the timeout is
  decimal and what happens on Ctrl-C
- Test the state shown for a button, on and off, not only the labels
- Test that Ctrl-C ends a monitor with no timeout and that an invalid
  timeout is rejected
- Link to v3: https://patch.msgid.link/20261013-b4-button-live-monitor-v3-0-3563b4d3ccdf@protonmail.com

Changes in v3:
- Split the show_button_status() refactor out of the monitor patch
- Reword commit messages: mention Ctrl-C and the zero timeout
- Link to v2: https://patch.msgid.link/20261010-b4-button-live-monitor-v2-0-004f47a4a7b1@protonmail.com

Changes in v2:
- Add Ctrl-C handling. Timeout of 0 now runs until Ctrl-C
- Use ANSI_* macros from ansi.h and plain \n instead of raw escapes
- Share state printing with "button list" (on/off/<inactive>/Error N)
  and probe all buttons once before the loop
- Match "monitor" with strcmp() and reject an invalid timeout
- Add documentation and sandbox tests
- Link to v1: https://patch.msgid.link/20261003-b4-button-live-monitor-v1-1-6a2934e71fbd@protonmail.com

To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>
Cc: Petr Hodina <petr.hodina@protonmail.com>
Cc: Marek Vasut <marek.vasut+renesas@mailbox.org>

---
Petr Hodina (4):
      cmd: button: factor out state printing from 'button list'
      cmd: button: add live monitor subcommand
      doc: button: document monitor subcommand
      test: button: add test for monitor subcommand

 cmd/button.c                 | 104 +++++++++++++++++++++++++++++++++++++++----
 doc/usage/cmd/button.rst     |  20 +++++++++
 test/py/tests/test_button.py |  47 +++++++++++++++++++
 3 files changed, 162 insertions(+), 9 deletions(-)
---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261002-b4-button-live-monitor-87b27d864cb6

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

