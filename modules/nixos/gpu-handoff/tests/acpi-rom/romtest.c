// Test-only: call the GPU's ACPI _ROM method the way an NVIDIA driver does,
// in 4 KiB chunks, and print a CRC of each chunk to compare with the file.
#include <linux/module.h>
#include <linux/acpi.h>
#include <linux/pci.h>
#include <linux/crc32.h>
MODULE_LICENSE("GPL");

static int full_size;
module_param(full_size, int, 0);

static void read_chunk(acpi_handle h, u64 off) {
  union acpi_object args[2];
  struct acpi_object_list in = { .count = 2, .pointer = args };
  struct acpi_buffer out = { ACPI_ALLOCATE_BUFFER, NULL };
  union acpi_object *o;
  acpi_status st;
  args[0].type = ACPI_TYPE_INTEGER; args[0].integer.value = off;
  args[1].type = ACPI_TYPE_INTEGER; args[1].integer.value = 0x1000;
  st = acpi_evaluate_object(h, "_ROM", &in, &out);
  if (ACPI_FAILURE(st)) { pr_info("ROMTEST off=%llu FAIL %s\n", off, acpi_format_exception(st)); return; }
  o = out.pointer;
  if (o && o->type == ACPI_TYPE_BUFFER)
    pr_info("ROMTEST off=%llu len=%u crc=%08x head=%*phN\n", off, o->buffer.length,
            crc32_le(~0, o->buffer.pointer, o->buffer.length) ^ ~0, 4, o->buffer.pointer);
  else
    pr_info("ROMTEST off=%llu type=%d\n", off, o ? o->type : -1);
  kfree(out.pointer);
}

static int __init romtest_init(void) {
  struct pci_dev *p = pci_get_domain_bus_and_slot(0, 1, PCI_DEVFN(0, 0));
  acpi_handle h;
  if (!p) { pr_info("ROMTEST no device at 01:00.0\n"); return -ENODEV; }
  h = ACPI_HANDLE(&p->dev);
  if (!h) { pr_info("ROMTEST no ACPI handle\n"); return -ENODEV; }
  read_chunk(h, 0); read_chunk(h, 0x1000); read_chunk(h, 0xF000); read_chunk(h, 0x10000);
  if (full_size) {  // whole image in order, like the driver does
    u32 crc = ~0; u64 off; ktime_t t0 = ktime_get();
    for (off = 0; off < full_size; off += 0x1000) {
      union acpi_object args[2];
      struct acpi_object_list in = { .count = 2, .pointer = args };
      struct acpi_buffer out = { ACPI_ALLOCATE_BUFFER, NULL };
      union acpi_object *o;
      args[0].type = ACPI_TYPE_INTEGER; args[0].integer.value = off;
      args[1].type = ACPI_TYPE_INTEGER; args[1].integer.value = 0x1000;
      if (ACPI_FAILURE(acpi_evaluate_object(h, "_ROM", &in, &out))) { pr_info("ROMTEST full FAIL at %llu\n", off); return -EIO; }
      o = out.pointer;
      crc = crc32_le(crc, o->buffer.pointer, o->buffer.length);
      kfree(out.pointer);
    }
    pr_info("ROMTEST full size=%d crc=%08x ms=%lld\n", full_size, crc ^ ~0, ktime_ms_delta(ktime_get(), t0));
  }
  pci_dev_put(p);
  return -EAGAIN; // don't stay loaded
}
module_init(romtest_init);
