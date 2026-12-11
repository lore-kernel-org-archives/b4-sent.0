From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Subject: [PATCH RFC 0/7] bus: mhi: add support for the flashless SDX55M
 modem
Date: Fri, 11 Dec 2026 02:51:11 +0100
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/2XN0WrDIBTG8VcRr3eKmpiYMEZhsAfY7SjleNRVV
 mOrbVIofffRbuxmt98Hv/+VV1+ir3xkV178HGvMEx+ZfGKcdjh9eoiOj4wroTqppIAlly+o7qJ
 1ghIIbAvYSBNIkfMy8CfGD8WHeHmgH/z97ZVvfsbij+dY4+n3Sb5WfARG9vzwhWyg4g4Lbg8ln
 zLl/Xbyy3ZWMA8gwNEQVNvonlpc51pXxzPuKae0opxe7un/phI91GSUFnCJmFMEP50TwqxBQEd
 IorU9WW3WDpfolpKt3/95FquHeyGeRib7VhNSMMa4wXpthsYL0Q3KWsJO6YGo7QIh39xu388jJ
 tJZAQAA
X-Change-ID: 20261210-work-sdx55m-rfc-b4-a318fc2cde1f
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Abel Vesa <abelvesa@kernel.org>, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Kishore Batta <kishore.batta@oss.qualcomm.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Johan Hovold <johan@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Daniel J Blueman <daniel@quora.org>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, mhi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=17102; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=pVwC4xMjsQ88GfVIwyYQKAnH2+aoAA83drBK7xSv4oo=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4u2r32355NY9ytO9tBVBW/d04qsVkRxbRf68Z4/l
 Xfan71bO0pZGMS4GGTFFFn00oL2WAW//P7uxe9wmDmsTCBDGLg4BWAizV6MDHMjX12d6ri3wTGB
 9/mjs6E/rjocmLH/MZuBRUVhSoTLrz0M/yy42NtubX3AemhG7XOVZVX//XfbzVHdNzntcvyDkqf
 Lt3MDAA==
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Xiaomi Mi Pad 5 Pro 5G (SM8250, "enuma") carries an SDX55M modem on
pcie2 that has no flash of its own. This series adds the pci_generic and
Sahara support needed to boot it from the host and keep it running.

It is an RFC because several design choices need your direction, most
importantly on how a DT host can put the endpoint in D3cold at runtime,
which this modem apparently requires to wake the host from M3. The
rationale and questions are listed below. I also ran into an issue with
QRTR HELLO handling since 7.3 that this series does not fix (see "QRTR
HELLO race").

The series applies on top of the Sahara v9 series [1] on qcom/for-next.
(note it does not apply cleanly on its base anymore) The last patch,
which adds the modem to the tested board DT, applies on top of the enuma
board series v5 [2]. Patches 1-5 are meant for the MHI tree, and patches
6-7 for the qcom tree.

Patches in the series
=====================

1. The binding for the modem's PCIe endpoint node, with a
   "qcom,flashless" property for a modem without flash of its own. In
   pci_generic, that property selects the flashless SDX55M profile
   (patch 2), which makes MHI load qcom/sdx55m/sbl1.mbn over BHI, the
   Sahara driver serve the rest of the boot chain from qcom/sdx55m/,
   and, with patch 4, also the modem's EFS sync.

2. A DT-selected profile for the flashless SDX55M:
   - The flashless SDX55M reports the same PCI IDs as the on-board
     SDX55 of the SC8280XP CRD, *including* the subsystem pair
     17cb:0306/17cb:010c.
   - Since 46af287cd5d7 ("bus: mhi: host: pci_generic: add support for
     sc8280xp-crd SDX55 variant") that 17cb:0306/17cb:010c pair selects
     the Foxconn SDX55 profile for the CRD modem, which boots from its
     own flash.

   The PCI ID table therefore cannot tell the CRD modem from the
   flashless one, so a "qcom,flashless" property on the endpoint's DT
   node selects the new profile for this modem, without affecting other
   devices (see question 1). The profile also routes the channels to
   event rings as downstream does, because the modem does not complete
   QMI control transfers on the shared control ring 0.

3. Sahara memory-debug for protocol 2.0 devices. The SDX55M uses the
   32-bit memory debug commands (0x9/0xa), which the Sahara v9 patches
   do not handle. It also makes the existing 64-bit path reset the
   device when the dump table read cannot be queued, as the 32-bit one
   does.

   This patch would fit better in Kishore's Sahara series [1], but patch
   4 depends on it: the modem's EFS sync uses the 32-bit commands too.

4. Answering the EFS sync without persisting it. After boot, the modem
   periodically hands its NV/EFS regions to the host with the Sahara
   memory-debug flow on channels 10/11. If nobody answers, the modem
   raises ERRFATAL and stops. Downstream answers with Qualcomm's ks
   tool, which writes the regions back to the m9kefs partitions; the
   stock firmware of this tablet runs

     ks -m -p /dev/mhi_0306_02.01.00_pipe_10 \
        -w /dev/block/bootdevice/by-name/ -t -1 -l -g mdm1

   This patch answers this sync solely to keep the modem alive, but does
   not persist the data, so NV changes are lost across reboots (see
   question 4); 5G mode, for example, must be re-enabled on each boot.

   It also reports a wakeup event for each packet received, and ends it
   when the modem acknowledges the final RESET, so autosleep does not
   suspend the system in the middle of a sync (see questions 5 and 6).
   Each event also expires after 1 s, because several Sahara error paths
   (e.g. a malformed HELLO or memory debug packet) return without
   sending RESET. A whole sync takes about 100 ms, so 1 s leaves a safe
   margin.

   The channel pair is named "SAHARA_EFS", so a controller opts into
   this flow by naming its channels, following the "QAIC_SAHARA"
   precedent. The alternative is to keep the "EFS" name that pci-epf-mhi
   and downstream use and add an opt-in flag to struct mhi_controller,
   if you prefer that.

5. Runtime PM off for this profile, through a new no_runtime_pm profile
   flag, while keeping M3 for system suspend, for reasons laid out below
   (see question 2).

6. GIC message-based interrupts on SM8250.

7. The modem on the enuma board, with pcie2 and its PHY enabled, its
   MSIs routed through the GIC (see question 7), the MDM2AP lines
   configured as on the Xperia edo boards, and AP2MDM_STATUS driven high
   and AP2MDM_ERRFATAL low, as downstream does.

M3 facts for this modem/board
=============================

- Stock Android never puts this modem into M3 at runtime. pcie2 is
  marked qcom,drv-supported there, so runtime suspend only drops the
  host side while the modem stays in M0 with the link held in L1ss by
  the ADSP. Modem-to-host wakes are in-band MSIs.

- The modem has no flash, so the host must serve its EFS sync requests.
  The first sync falls due about 90 s after mission mode and later ones
  at irregular intervals. With the EFS channel deliberately unbound (and
  M3 never entered), the modem raises ERRFATAL ~110 s after mission mode
  on each boot. With the channel bound, it stays up as expected.

- In D3hot the modem does not assert WAKE#, and the firmware contains
  the strings "WAKE# issued in D3cold" and "Wake up request deferred.
  Current D state = %d", which corroborate what I observed, i.e. that it
  asserts WAKE# only from D3cold, despite PME being enabled on the
  endpoint and the root port (PMCSR "PME-Enable+", RootCtl
  "PMEIntEna+").

  This means that when a sync falls due during runtime M3, the host is
  not woken, the sync is not served, and the modem dies with ERRFATAL.

- Upstream, pcie-qcom enters D3cold only in system suspend: 2cc0e7454c78
  ("PCI: qcom: Add D3cold support") takes the link down in the noirq
  suspend path when pci_host_common_d3cold_possible() allows it. And
  with D3cold, modem M3 suspend/resume actually works as expected: the
  modem asserts WAKE#, the link comes back, M3 to M0 succeeds and the
  EFS sync is served.

  Notably, though, the EFS sync fully resumes the system from s2idle,
  and the system then stays awake until userspace suspends it again (see
  question 5).

  Side note: this needs CONFIG_HOTPLUG_PCI_PCIE=y, because without it
  the PCI core does not let the Root Port enter D3 (see d4c79b63d82d
  ("PCI: Allow D3 for native hotplug-capable Root Ports on non-x86
  platforms")). My understanding is that this option causes issues with
  some other SoCs (8280xp?), hence it is not in the arm64 defconfig
  (yet?).

- Most importantly, *runtime* D3cold is supported neither by pcie-qcom
  nor, as far as I can see, by any other upstream DT host controller
  driver (see question 3). On ACPI systems this is handled with _PR3,
  which is why standalone M.2 SDX55 modules presumably have no such
  issues and M3 just works. (Besides, these keep their EFS in their own
  flash, so they have no deadline on host sync to deal with in the first
  place.)

QRTR HELLO race
===============

Since 7.3, the modem announces only 11 of its 43 QRTR services,
intermittently on 7.3 and on every boot on qcom/for-next. This started
with 544d85de4dc2 ("net: qrtr: Send HELLO message on endpoint register")
and 6a5719cc3ef2 ("net: qrtr: resend HELLO on MHI resume"), which make
the host send its HELLO at endpoint registration and no longer answer
the peer's HELLO. The SDX55M, however, sends its own HELLO and expects
the host to answer it, as the QRTR protocol prescribes — if a host's
HELLO goes out first it is *not* preemptively accepted.

The race condition depends on when the modem's HELLO arrives:

- On a boot where the modem announces only 11 services, our HELLO went
  out before the modem's, and the modem then sent its HELLO twice. On a
  boot where the modem's HELLO arrived first, all 43 services came up.
- Our registration HELLO is addressed to 0xffffffff, because the peer
  node id is not known yet. Deliberately addressing it to node 2 did not
  prevent the 11-service failure, though, so the pending series "net:
  qrtr: Add support for using identical MHI endpoint devices" [3] is not
  a fix here.
- With both 544d85de4dc2 and 6a5719cc3ef2 reverted, so the host answers
  every peer HELLO again, all 43 services come up.

I will report this on netdev separately, unless you know of a fix I
should apply here instead.

Other known issues
==================

- Autosleep can hang the SoC: in two runs, one s2idle cycle hung after
  many good ones, with no key or RTC wake and only a forced reboot
  recovering it. In my testing, accessing pcie2 while its link is down
  or only half up hangs the SoC, so I suspect that repeated D3cold
  cycling eventually hits that window, but I have not traced it.

- Since 071e245ab749 ("PCI: Add support for PCIe WAKE# interrupt"), the
  WAKE# interrupt storms on resume whenever the device still holds WAKE#
  low. That commit requests WAKE# as level-low, and dpm_resume_noirq()
  re-enables the IRQ while the modem still holds WAKE# low, so it fires
  until device_wakeup_disarm_wake_irqs() disables it. This affects any
  root port with wake-gpios whose device holds WAKE# across resume, like
  this modem does whenever it wakes the host, e.g. for an EFS sync or
  continuously under autosleep, because autosleep skips the ModemManager
  sleep hooks, so the modem keeps its QMI indications registered. I will
  report this separately on the WAKE# patch thread.

Questions
=========

1. Is a vendor property on the PCI endpoint node an acceptable way to
   pick an MHI profile when the PCI IDs collide? Patch 1 adds
   "qcom,flashless" to the binding, and patch 7 sets it on the enuma
   board. If not, how else can this particular configuration be
   differentiated?

2. Is a per-profile no_runtime_pm flag acceptable until runtime D3cold
   exists, or would you rather see no_m3? no_m3 would also skip M3 in
   system suspend, which does work fine. Alternatively, clearing D3hot
   from the endpoint's PME support would let the existing
   pci_pme_capable(pdev, PCI_D3hot) check skip runtime suspend. Either
   way, this overlaps with "bus: mhi: Fix broken runtime PM design" [4],
   which moves runtime PM to the MHI client drivers.

3. For runtime M3, would linux-pci accept runtime PM callbacks in
   pcie-qcom that:
   - reuse the noirq D3cold path (PME_Turn_Off, PERST#, rails and
     clocks off),
   - drop the probe-time runtime reference,
   - gate on pci_host_common_d3cold_possible(),
   - and let the WAKE# IRQ runtime-resume the host?

   Notably, downstream SM8150 kernels (msm-4.14), on phones with a
   flashless SDX50M, do this from their MHI controller driver: real M3,
   then PME_Turn_Off, PERST# and the root complex clocks and rails off
   through msm_pcie_pm_control(), with WAKE# runtime-resuming the link.
   Upstream, 071e245ab749 ("PCI: Add support for PCIe WAKE# interrupt")
   already runtime-resumes the device whose node has wake-gpios (here
   the Root Port) on WAKE#.

   Or is there another preferred model for runtime D3cold on DT hosts?

4. Patch 4 reads the offered EFS regions and hands them to devcoredump,
   which completes the exchange but does not persist the data; a side
   effect is one devcoredump per sync. Downstream, the ks tool writes
   them back to the m9kefs partitions, from which the host serves them
   as efs1-3 on the next boot. Should a linux-msm userspace tool persist
   them from the existing devcoredump output, as rmtfs does for
   integrated modems, or should the Sahara driver expose a dedicated EFS
   interface, like the one it has for the DDR training data?

5. The EFS sync seems meant to wake the host unconditionally, and each
   sync fully resumes the system from s2idle. Patch 4 reports a wakeup
   event while serving it, so /sys/power/autosleep could put the host
   back to sleep afterwards, but only if userspace uses autosleep and
   wakeup sources the way Android does, which AFAIK no mainstream
   distribution does. Is that the expected model?

6. Patch 4 reports the EFS channel's wakeup events from the Sahara
   driver. Alternatively, should the MHI core report these wakeup events
   for wake-capable channels, instead of each client driver?

7. With the controller's internal MSI receiver (iMSI-RX), the controller
   does not catch the modem's MSI writes: they go out as ordinary DMA
   writes, which the SMMU faults because nothing is mapped at that
   address, so every MHI event is lost. Patch 7 routes them through the
   GIC instead. The QCA6390 on pcie0 works with iMSI-RX, though, so I
   cannot tell whether this is specific to pcie2 or to this modem.
   Should msi-map rather go to pcie2 in sm8250.dtsi?

Testing
=======

Tested on the Xiaomi Mi Pad 5 Pro 5G with postmarketOS on qcom/for-next,
and earlier on 7.1 and 7.3. The modem boots from the host, reaches
mission mode, keeps its EFS sync served, and carries dual-stack data
through ModemManager.

To test on other hardware, beyond this series you need:

- The Sahara series [1], with CONFIG_MHI_SAHARA enabled.
- The enuma board series [2], for patch 7.
- The modem firmware from the device's own modem partition, staged under
  qcom/sdx55m/, because the modem most likely accepts only firmware
  signed for that device, as on this board. The EFS images (efs1-3.bin)
  and the DDR training data (mdmddr.mbn) come from their own partitions
  (mdm1m9kefs1-3 and mdmddr on this board; the names may differ on other
  devices).
- The modem's MCFG/SO tree (image/modem_pr from the modem partition),
  served over QRTR by tqftpserv.
- DT like patch 7: the modem node with "qcom,flashless", plus the
  board-specific GPIO and MSI configuration (on this board, MSIs routed
  through the GIC and AP2MDM_STATUS high).
- CONFIG_HOTPLUG_PCI_PCIE=y, for D3cold in system suspend (see above).
- ModemManager with merge request !1443 [5], which adds mhi_net data
  ports to the qcom-soc plugin.
- Since 7.3, reverting 544d85de4dc2 ("net: qrtr: Send HELLO message on
  endpoint register") and 6a5719cc3ef2 ("net: qrtr: resend HELLO on MHI
  resume") to mitigate the QRTR HELLO race explained above.

This series was developed with AI coding assistants, most recently
Claude Opus 5.5, Claude Fable 5.2 and Astra 6.2. They drafted ~3/4 of
the code, analysed downstream sources, test logs, and wrote harnesses
facilitating testing of these patches. I reviewed every single change.

[1] https://lore.kernel.org/r/20261013-sahara_protocol_new_v2-v9-0-dc9f24357c4a@oss.qualcomm.com
[2] https://lore.kernel.org/r/20261207-sm8250-xiaomi-enuma-v5-0-6cac04b7cb58@dawidwrobel.com
[3] https://lore.kernel.org/r/20261114-qrtr-multi-ep-v6-0-2eb9885659e2@oss.qualcomm.com
[4] https://lore.kernel.org/r/20260522-mhi_runtimepm-v2-0-fbebf41a82bb@oss.qualcomm.com
[5] https://gitlab.freedesktop.org/mobile-broadband/ModemManager/-/merge_requests/1443

---
Dawid Wróbel (7):
      dt-bindings: net: wwan: add Qualcomm SDX55M flashless modem
      bus: mhi: host: pci_generic: add a DT-selected flashless SDX55M profile
      bus: mhi: sahara: support the 32-bit memory debug commands
      bus: mhi: sahara: answer the SDX55M EFS sync without persisting it
      bus: mhi: host: pci_generic: keep the flashless SDX55M out of runtime M3
      arm64: dts: qcom: sm8250: enable GICv3 message-based interrupts
      arm64: dts: qcom: sm8250-xiaomi-enuma: add the SDX55M modem

 .../devicetree/bindings/net/wwan/qcom,sdx55m.yaml  |  56 ++++
 arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts   |  49 ++++
 arch/arm64/boot/dts/qcom/sm8250.dtsi               |   3 +
 drivers/bus/mhi/host/clients/sahara/sahara.c       | 287 ++++++++++++++++-----
 drivers/bus/mhi/host/pci_generic.c                 | 154 ++++++++++-
 5 files changed, 478 insertions(+), 71 deletions(-)
---
base-commit: 1745cacf888d9be5893e00692bbca6259cc46fca
change-id: 20261210-work-sdx55m-rfc-b4-a318fc2cde1f
prerequisite-message-id: <20261013-sahara_protocol_new_v2-v9-0-dc9f24357c4a@oss.qualcomm.com>
prerequisite-patch-id: 2e4bbf0ac01c898319d93aa10a45cfa513be9ee4
prerequisite-patch-id: 53850780345531e04f42d026037c5a8dcd576bbb
prerequisite-patch-id: 5ec86ebf7c61f0fe9ba92ed89d475e599660eea3
prerequisite-patch-id: ce808655afd5bacf732bfd970d6cd2769f032ec0
prerequisite-patch-id: 8df4aae0ee8e67caef930a3f698e25d28055bd33
prerequisite-patch-id: a594792606b86bc1959cc64ed220a900e8c988a4
prerequisite-patch-id: a55692f22a82b432a230ff2b800ba2b1137ce34f
prerequisite-message-id: <20261207-sm8250-xiaomi-enuma-v5-0-6cac04b7cb58@dawidwrobel.com>
prerequisite-patch-id: ff1af119b678e48ab6d4e0a147f480352db05db6
prerequisite-patch-id: b7c9dcc17485cd7da6d04de1db8f843e8147825e
prerequisite-patch-id: 39b5041a461f2b2d4016b27ceed5cf8e53c69102

Best regards,
-- 
Dawid Wróbel <me@dawidwrobel.com>

