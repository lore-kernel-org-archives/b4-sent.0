From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 01:43:11 +0100
Subject: [PATCH v4 3/4] doc: button: document monitor subcommand
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-button-live-monitor-v4-3-c525e7dfac94@protonmail.com>
References: <20261215-b4-button-live-monitor-v4-0-c525e7dfac94@protonmail.com>
In-Reply-To: <20261215-b4-button-live-monitor-v4-0-c525e7dfac94@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, David Heidelberg <david@ixit.cz>, 
 Simon Glass <sjg@chromium.org>, Petr Hodina <petr.hodina@protonmail.com>, 
 Marek Vasut <marek.vasut+renesas@mailbox.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797295391; l=1893;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=xRlDui7Tq28JnaSKmYEZCVKgVDxqTYXMVUBCYddjmfI=;
 b=I2yT69zCqrbe+joUQ0zbR7dwWAm3NhuNV8fglPGfdNpHwVqkW5n791A+lia7+c6N1ikBhi7OF
 t5BM1hCgHsfDch29yXOBRAhHzfPtxWs9yr9w0MzuBeQSytpcCME67xO
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the monitor subcommand to the synopsis, description and return
value table of the button command page.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 doc/usage/cmd/button.rst | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/doc/usage/cmd/button.rst b/doc/usage/cmd/button.rst
index 0b58b91e8da..bfe927855a3 100644
--- a/doc/usage/cmd/button.rst
+++ b/doc/usage/cmd/button.rst
@@ -12,6 +12,7 @@ Synopsis
 ::
 
     button list
+    button monitor [timeout_ms]
     button <name>
 
 Description
@@ -43,6 +44,23 @@ A list of all available buttons and their status can be displayed using
 If a button device has not been probed yet, its status will be shown as
 *<inactive>* in the list.
 
+To watch the buttons live, for example to check the wiring of a device, use
+
+::
+
+    button monitor [timeout_ms]
+
+This probes all buttons, clears the screen and shows a table of their status
+in the same format as *button list*: *on*, *off*, *<inactive>* if a button
+failed to probe, or *Error* followed by the error code. The table is redrawn
+every 100ms, together with the time left. The console must understand ANSI
+escape sequences.
+
+The command ends when *timeout_ms* milliseconds have elapsed or when Ctrl-C
+is pressed. *timeout_ms* is a decimal number of milliseconds and defaults to
+5000. A value of 0 means that there is no timeout, so the command runs until
+Ctrl-C is pressed.
+
 Configuration
 -------------
 
@@ -61,6 +79,8 @@ The variable *$?* takes the following values
 +---+-----------------------------+
 | 0 | button list was shown       |
 +---+-----------------------------+
+| 0 | button monitor ended        |
++---+-----------------------------+
 | 1 | button not found            |
 +---+-----------------------------+
 | 1 | invalid arguments           |

-- 
2.56.1

