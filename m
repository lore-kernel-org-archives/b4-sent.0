From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/2] serial: release the port resources in release_port
Date: Tue, 01 Dec 2026 23:20:23 +0400
Message-Id: <20261201-s2p-lpr-tty-v1-0-599ae5139f12@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3WKjAt2cgiLdkpJKXRPLFCOzZNO0RAvDFCWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgBhQfqTbwAAAA==
X-Change-ID: 20261201-s2p-lpr-tty-49d26c5fa81d
To: Jiri Slaby <jirislaby@kernel.org>, John Crispin <john@phrozen.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, linux-serial@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152826; l=1218;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=EWTC6ehCUBn1DYc9gYbPqz76VFfXJeHISzdVDv7Gw7M=;
 b=MHZ5Jwu6RSqFNv/P4qCQM73FIhbP40tHzaUW5/fpa8pIDaMFZudClruL7+SDSG6bXcS3iU4H9
 Fmlu06WewpdCEwAsvcv1krLaGhK4Qb4BTEODhhKTzsafZz7POXNgHcE
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lantiq and pic32_uart get their port resources with devm in
request_port and do not release all of them in release_port. On lantiq
TIOCSERCONFIG then ends in a NULL pointer access, on pic32 each
TIOCSERCONFIG leaks a mapping.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>

---
Arina Kharlamova (2):
      serial: lantiq: release the memory region in release_port
      serial: pic32_uart: unmap the registers in release_port

 drivers/tty/serial/lantiq.c     | 6 ++++++
 drivers/tty/serial/pic32_uart.c | 2 ++
 2 files changed, 8 insertions(+)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-s2p-lpr-tty-49d26c5fa81d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

