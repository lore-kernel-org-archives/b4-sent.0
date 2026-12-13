From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH RFC 0/2] gpio: Request dedicated parent IRQs in gpiolib
Date: Sun, 13 Dec 2026 22:42:08 +0300
Message-Id: <20261213-cs75xx-gpio-parent-irq-v1-0-3df4e9476594@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBAAv0L27Ca0KBivJj7Aq/GA7YLroZRdN
 E0If7fAcSaZmUFJmBQuxQxCP1YeQgZzKMC929ATss8MtrS1saZCp80pJewjDxhboTAhy4h09GV
 1bjzVxkGOo1DHaRs/4H67wnOX+n19yE3rEpblDzrz1ct/AAAA
X-Change-ID: 20261213-cs75xx-gpio-parent-irq-e4d0387de61c
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, linux-gpio@vger.kernel.org
Cc: Thomas Gleixner <tglx@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797190928; l=3057;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=7X0Qa9IfugErySO+udwgmmRZMPzvtPXVPZi8DO8h0bo=;
 b=bRvyKlrH6UBTXcEIJHzbAGTfYZAPuGdxkhC/aH4kF2F0CUptHgl9f1VjEounl7sfwVMD0SEo6
 e7ShvppsLRLAsTYou2jire6VBJRxEJg4J5X9c1AIeicAJkyGFfAAsp1
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

The CS75xx GPIO driver uses a chained interrupt handler for each
removable bank. Detaching a chained handler does not wait for an
invocation already dispatching interrupts from that bank. The child
IRQ mappings can then disappear while the handler is still using
them.

There is also a setup ordering issue. The simple domain becomes
visible before gpiolib installs the chained handler, and the handler
can run before gpiolib has stored gc->irq.domain.

This RFC lets gpiolib request a dedicated parent IRQ from the domain
init callback. The handler gets the domain itself as dev_id, so it
can run as soon as request_irq() installs it. If the parent is busy,
domain creation fails before publication. On removal, gpiolib calls
free_irq() before disposing of any child mappings. Waiting until the
domain exit callback would be too late for that ordering.

The first user has one parent, an immutable IRQ chip and a simple
domain with dynamic IRQ allocation. Would this opt-in be useful for
other removable GPIO controllers, or would you prefer to keep the
parent action in the individual driver?

The series is based on gpio/for-next at 7da9712c2b3c. I built the
ARM objects with GPIO_CS75XX both built in and set to a module. I also
compiled the affected objects together with the irqdomain init_data
change from tip/irq/drivers and Thomas's five patches [1]. The GPIO
patches can be applied on their own.

On an Almond+ I tested the same GPIO changes in a local board
kernel. I used the reset key input as a high-level interrupt and
observed one parent IRQ on each of four runs. For the other four
trigger modes (low level, rising edge, falling edge and both edges),
I checked the configuration and dispatched the child IRQ in software.
The input stayed high.
In three unbind and rebind cycles, claiming the parent IRQ prevented
probe with -EBUSY without leaving a GPIO device or domain behind.
Releasing it allowed probe to succeed again.

In a two-CPU ARM QEMU test with a synthetic GPIO chip, one CPU ran
the parent handler while the other removed the chip. I kept the
handler active for 2 ms after the parent shutdown callback. The
child mapping remained valid in the handler and the descriptor was
gone when removal completed. All 24 iterations passed with the CPU
roles alternating.

[1] https://lore.kernel.org/all/20261211162752.390735087@kernel.org/

---
Fil Dunsky (2):
      gpio: Allow gpiolib to request a dedicated cascade IRQ
      gpio: cs75xx: Request the bank interrupt through gpiolib

 Documentation/driver-api/gpio/driver.rst | 12 ++++++++++
 drivers/gpio/gpio-cs75xx.c               | 15 ++++++------
 drivers/gpio/gpiolib.c                   | 41 ++++++++++++++++++++++++++++++--
 include/linux/gpio/driver.h              | 14 +++++++++++
 4 files changed, 72 insertions(+), 10 deletions(-)
---
base-commit: 7da9712c2b3ccf28eb0775bb21370fd9cee6d243
change-id: 20261213-cs75xx-gpio-parent-irq-e4d0387de61c

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

