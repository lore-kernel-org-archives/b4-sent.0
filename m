From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/2] serial: pic32_uart: fix two error and remove paths
Date: Tue, 01 Dec 2026 02:57:16 +0400
Message-Id: <20261201-s2p-v02-v1-0-3d50322ceb25@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AQAyF4atI1ybpdCHhKmKhFLVApohE5u4Gy
 y/537vBJKgYVNkNQU41XZcEn2fQTe0yitM+GQip8J5KZ7S5E8kxErOnlpERUr0FGfT6nurmtx0
 8S7e/c4jxAfXErtZrAAAA
X-Change-ID: 20261129-s2p-v02-b02bb12ab0b0
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Jiri Slaby <jirislaby@kernel.org>, Alan Cox <alan@linux.intel.com>, 
 Joshua Henderson <joshua.henderson@microchip.com>, 
 Ralf Baechle <ralf@linux-mips.org>, 
 Andrei Pistirica <andrei.pistirica@microchip.com>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079439; l=794;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=nLBFC3XTziVtYb/hC0MwWVv2mTG19DbS/N3ItHj3SxE=;
 b=Mh7UBMZ4J0tgwLF+ziPXCpShpA3D5hGXsLT7oRoobayu8eNT7fSN5bieLFGuZiEDHXBQeAF8P
 7WWffk3+GjgB9hBmeaWgFPSe7MmLxlscCbTzdqwRs0AzKOzZxbF42mz
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the PIC32 UART driver. The error path of
pic32_uart_startup() frees the interrupt whose request has just failed,
and pic32_uart_remove() disables a clock that the shutdown of the port
has already disabled.

Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.

---
Arina Kharlamova (2):
      serial: pic32_uart: do not free an IRQ that failed to be requested
      serial: pic32_uart: do not disable the clock in remove

 drivers/tty/serial/pic32_uart.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)
---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v02-b02bb12ab0b0

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

