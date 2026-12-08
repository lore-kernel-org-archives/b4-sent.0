From: Radu Sabau <radu.sabau@analog.com>
Subject: [PATCH v2 0/6] iio: imu: adis: Use a kfifo buffer for the devices
 with a FIFO
Date: Tue, 08 Dec 2026 14:05:17 +0200
Message-Id: <20261208-adis-fifo-v2-0-7641a629553d@analog.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAH3yF2sC/22QMW7DMAxFrxJorgpKtmwzU+9RZCAlMlHRxKnlB
 C2C3L2yDXTq+KHPx0c9TJEpSzH73cNMcs8lj5ca/MvOxBNdjmJzqtl48J1zvrGUcrGadbQeCbn
 FRhsOpvavk2j+Xlnvhy2XG39InBfA0jjlMo/Tz7rs7pbef9y7s2C1o4RS6eLwjS70OR5f43g2h
 +dGnuTrVmXnbZ250hxPVXW/w9ahA6DoPQT1QxuAewwKnAioYdaeGye6Gv9NsXgYBKnqxJgGbDC
 S76gD0cRDPbFH5UFpmWIqYqvLOc/1o4Ri7EPqoYUwAIUWMHjFVB9EOlAW6D25Kv78BSj4nbdtA
 QAA
X-Change-ID: 20261123-adis-fifo-29a9b493f3b5
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Radu Sabau <radu.sabau@analog.com>
Cc: linux-iio@vger.kernel.org, linux@analog.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796731526; l=5594;
 i=radu.sabau@analog.com; s=20261001; h=from:subject:message-id;
 bh=GDR0WGzCELX8yOaRBYN8c04ohdDJTMQepcz/obX8oOw=;
 b=1yfMM9IuLpBvsQwVaVGidyNlnlFNMYCwCiwE1c4N7RvSjOKqYrFF+Jj0txSpcV+6tlqV7afto
 9/CWc2gvQ5gCIyyeX3S0/9zTfzItzQTpM1Y8PfdJpYKMBATHWNykDF5
X-Developer-Key: i=radu.sabau@analog.com; a=ed25519;
 pk=XOZSO/Ut8qfYw7khL8lUF65Pgl+VLihISyS+Iy9jY8c=
X-Endpoint-Received: by B4 Relay for radu.sabau@analog.com/20261001 with auth_id=1094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series follows the ADIS16607 driver, which was applied without its
buffered capture so that the adislib part could be done first, as
suggested in the review of that series.

The devices with a hardware FIFO (has_fifo, the ADIS1657x variants of the
adis16475 driver so far) capture through the triggered buffer. Their FIFO
interrupt is requested with iio_trigger_generic_data_rdy_poll() as the
threaded handler, which calls iio_trigger_poll() from the IRQ thread, even
though that helper is meant for hard interrupt context, and the capture then
depends on whatever trigger is selected.

The series applies on top of "iio: imu: adis16475: Use the reset timeouts of
the ADIS1657x", which is already in the testing branch of iio.git and was
part of v1 as its first patch.

Patch 1 adds a helper to adislib that sets up a kfifo buffer and requests
the FIFO interrupt as a oneshot threaded IRQ running a handler supplied by
the driver. The interrupt is requested disabled and the driver enables and
disables it from its buffer setup functions. It is masked on the host
because the devices using the helper cannot mask it themselves
(unmasked_drdy), which the function comment and the commit message explain.

Patches 2 and 3 convert the adis16475 FIFO variants. Patch 2 passes the
device and the timestamp to the sample helpers instead of the poll
function, so they do not depend on being called from a trigger handler,
and patch 3 does the conversion. The trigger/current_trigger attribute of
these devices is kept as it was, so there is no change in the interface,
but the buffer does not use the trigger any more: writing it is accepted
and has no effect, and a buffer can now also be enabled without selecting
one. This is the same approach hid-sensor-trigger takes for the same
reason. The driver registers that trigger itself, only for the variants
that already had it.

Patch 4 removes the FIFO handling from the data ready trigger, which no
device uses any more.

Patches 5 and 6 add the buffered capture to the adis16607 on top of the
helper, and the reporting of loss of external sync, which was left out of
the base series as it is reported from the FIFO interrupt handler.

Notable points for reviewers:

 - The FIFO interrupt is level triggered and oneshot, so the line stays
   masked until the handler has drained the FIFO, and it is enabled only
   while the buffer is, from the buffer setup functions. disable_irq() is
   called without the adis lock, as the handler takes it and
   disable_irq() waits for it. As the interrupt is a level, nothing is
   lost while it is masked.

 - The adis16607 does not register a trigger: it never had that
   interface, so there is nothing to keep compatible.

 - On the adis16607 the device cannot mask DEV_NOK by itself: unrouting it
   leaves the pin on its weak pull-up, which reads as asserted. The
   interrupt is therefore masked on the host.

 - The adis16607 works without the interrupt as it did before this series:
   without one no buffer is set up and the FIFO setup is skipped, so it
   keeps doing direct reads. When there is one, its type is taken from
   firmware.

 - This was tested on a Raspberry Pi 4 with an ADIS16607 and an
   ADIS16577-2 wired over SPI.

Link to the ADIS16607 series: https://lore.kernel.org/r/20261118-adis16607-v7-0-707609737691@analog.com

---
Changes in v2:
- Dropped the reset timeouts patch, it is applied to the testing branch of
  iio.git. The series is based on it, see prerequisite-patch-id.
- Patch 1: explain why the interrupt is masked on the host (function
  comment and commit message). The helper fails without an interrupt, and
  devm_adis_register_fifo_trigger() is removed.
- Patch 3: the trigger/current_trigger registration moved from adislib to
  the adis16475 driver, and is limited to the six variants that already
  had it, through a chip info flag.
- Patch 5: the interrupt is optional again as in the applied driver, without
  one there is no buffer. Its type is taken from firmware, with no default.
- Link to v1: https://patch.msgid.link/20261123-adis-fifo-v1-0-f6ad9e493e19@analog.com

To: Jonathan Cameron <jic23@kernel.org>
To: David Lechner <dlechner@baylibre.com>
To: Nuno Sá <nuno.sa@analog.com>
To: Andy Shevchenko <andy@kernel.org>
To: Michael Hennerich <Michael.Hennerich@analog.com>
To: Radu Sabau <radu.sabau@analog.com>
Cc: linux-iio@vger.kernel.org
Cc: linux@analog.com

---
Radu Sabau (6):
      iio: imu: adis: Add a kfifo buffer setup helper for FIFO devices
      iio: imu: adis16475: Pass the device and timestamp to the sample helpers
      iio: imu: adis16475: Use a kfifo buffer for the devices with a FIFO
      iio: imu: adis: Drop the FIFO handling from the data ready trigger
      iio: imu: adis16607: Add FIFO-based buffered capture
      iio: imu: adis16607: Report loss of external sync

 drivers/iio/imu/Kconfig        |   3 +
 drivers/iio/imu/adis16475.c    | 111 +++++++----
 drivers/iio/imu/adis16607.c    | 410 +++++++++++++++++++++++++++++++++++++++--
 drivers/iio/imu/adis_buffer.c  |  51 +++++
 drivers/iio/imu/adis_trigger.c |  47 +++--
 include/linux/iio/imu/adis.h   |  24 +++
 6 files changed, 591 insertions(+), 55 deletions(-)
---
base-commit: 2eacc75d7040580a540952f9d2eaee60fbe072a1
change-id: 20261123-adis-fifo-29a9b493f3b5
prerequisite-patch-id: 9419100ac2205f28450b795f0bda0a3bbf7b31ef
prerequisite-patch-id: be208e9a202ccd8939ca26a60efdb83f379fb8fa

Best regards,
--  
Radu Sabau <radu.sabau@analog.com>

