From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH RFC 0/2] accel/amdxdna: Limit cross-process queries to
 CAP_PERFMON
Date: Wed, 09 Dec 2026 06:36:26 +0000
Message-Id: <20261209-amdxdna-query-perm-v1-0-1eef72bd1564@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOr2GGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3cTclIqUvETdwtLUokrdgtSiXF0LQ3MLs9RUizSzJHMloMaCotS
 0zAqwodFKQW7OSrEQweLSpKzU5BKQcUq1tQDRWnPCewAAAA==
X-Change-ID: 20261209-amdxdna-query-perm-81786ee8f6b7
To: ogabbay@kernel.org, lizhi.hou@amd.com, mamin506@gmail.com
Cc: superm1@kernel.org, linux-kernel@vger.kernel.org, max.zhen@amd.com, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796798186; l=1857;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=SznQ6jJ5FNlPfldoj9p/xvOOkkVkAgBs7dzlhAIL7oU=;
 b=DH7BQTbR/6fiCL1TntZ0b3YEe/KpwYaD0oyNIp5Bfn2CclVINYV0kMfh04NBcEofc+rBM8mg1
 U5PlsXgvt4AAnzDiet7A57aWyn4qxiPm9kL8JqyoBq8GkG99cAXrx7T
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The hardware context queries and the BO usage query of amdxdna return
data about every process that uses the NPU to any user who can open the
accel node: PIDs, command counters, PASIDs, heap and BO memory use, QoS
settings and firmware error state with program counters.

These patches limit the data about other processes to callers with
CAP_PERFMON or CAP_SYS_ADMIN. Other callers only get the data of their
own process. The caller's process is compared through drm_file->pid
rather than client->pid, which is fixed at open time and can be wrong
for inherited or passed file descriptors and after PID reuse.

I'm sending this as an RFC because it changes what existing tools see.
The XRT SHIM uses these queries for its hardware context and memory
usage reports. Unprivileged monitoring processes will no longer see
contexts owned by other processes, including those of the same user,
and a report may then say that no hardware contexts are running while
other processes use the NPU. Privileged queries keep the full device
view. If you would rather allow the same user, or keep the queries open
and limit only some of the fields, I can change that.

Found by code inspection. Compile tested on x86_64 (W=1 and sparse, no
new warnings); I don't have a Ryzen AI NPU, so this is not tested on
hardware.

---
Suyuan Wang (2):
      accel/amdxdna: Only show other processes' hardware contexts with CAP_PERFMON
      accel/amdxdna: Don't report another process's BO usage without CAP_PERFMON

 drivers/accel/amdxdna/aie2_pci.c        | 11 +++++++++++
 drivers/accel/amdxdna/amdxdna_gem.c     |  9 ++++++++-
 drivers/accel/amdxdna/amdxdna_pci_drv.c |  4 +++-
 drivers/accel/amdxdna/amdxdna_pci_drv.h | 14 ++++++++++++++
 include/uapi/drm/amdxdna_accel.h        |  8 ++++++--
 5 files changed, 42 insertions(+), 4 deletions(-)

