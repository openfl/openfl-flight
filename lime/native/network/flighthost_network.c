/*
 * The device's network interfaces, for lime.net.NetworkInterface. Carried from Lime 8.4.0-rc.1 (MIT):
 * project/src/net/NetworkInterfaceBindings.cpp, its POSIX listing through getifaddrs. The records are Lime's:
 * one per interface, fields split by 0x1F and records by 0x1E. Recorded in agents/flight-gaps.md.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_network.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if !defined(_WIN32) && !defined(__EMSCRIPTEN__)
#define FLIGHTHOST_NETWORK_POSIX
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <unistd.h>
#if defined(__APPLE__)
#include <net/if_dl.h>
#else
#include <netpacket/packet.h>
#endif
#endif

typedef struct
{
    char *data;
    size_t length;
    size_t capacity;
    int failed;
} Text;

static void text_append(Text *text, const char *value, size_t length)
{
    if (text->failed) return;
    if (text->length + length + 1 > text->capacity)
    {
        size_t capacity = text->capacity ? text->capacity : 1024;
        while (text->length + length + 1 > capacity) capacity *= 2;
        char *data = (char *)realloc(text->data, capacity);
        if (!data)
        {
            text->failed = 1;
            return;
        }
        text->data = data;
        text->capacity = capacity;
    }
    memcpy(text->data + text->length, value, length);
    text->length += length;
    text->data[text->length] = 0;
}

static void text_add(Text *text, const char *value) { text_append(text, value, strlen(value)); }

static void text_field(Text *text, const char *value)
{
    text_append(text, "\x1F", 1);
    text_add(text, value);
}

#ifdef FLIGHTHOST_NETWORK_POSIX
static void hardware_address(const unsigned char *data, int length, char *result, size_t size)
{
    result[0] = 0;
    size_t used = 0;
    for (int i = 0; i < length && used + 4 <= size; i++)
        used += (size_t)snprintf(result + used, size - used, i == 0 ? "%02X" : "-%02X", data[i]);
}

static int prefix_length(const struct ifaddrs *entry)
{
    if (!entry->ifa_netmask) return 0;
    const unsigned char *mask;
    int length;
    if (entry->ifa_addr->sa_family == AF_INET)
    {
        mask = (const unsigned char *)&((const struct sockaddr_in *)entry->ifa_netmask)->sin_addr;
        length = 4;
    }
    else
    {
        mask = (const unsigned char *)&((const struct sockaddr_in6 *)entry->ifa_netmask)->sin6_addr;
        length = 16;
    }
    int bits = 0;
    for (int i = 0; i < length; i++)
        for (unsigned char bit = 0x80; bit; bit >>= 1)
            if (mask[i] & bit) bits++;
    return bits;
}

/* The interface's hardware address, from its link-layer entry, or "" */
static void interface_hardware_address(struct ifaddrs *list, const char *name, char *result, size_t size)
{
    result[0] = 0;
    for (struct ifaddrs *entry = list; entry; entry = entry->ifa_next)
    {
        if (!entry->ifa_name || strcmp(entry->ifa_name, name) != 0 || !entry->ifa_addr) continue;
#if defined(__APPLE__)
        if (entry->ifa_addr->sa_family != AF_LINK) continue;
        const struct sockaddr_dl *link = (const struct sockaddr_dl *)entry->ifa_addr;
        hardware_address((const unsigned char *)LLADDR(link), link->sdl_alen, result, size);
        // iOS gives apps this address in place of the real one
        if (strcmp(result, "02-00-00-00-00-00") == 0) result[0] = 0;
#else
        if (entry->ifa_addr->sa_family != AF_PACKET) continue;
        const struct sockaddr_ll *link = (const struct sockaddr_ll *)entry->ifa_addr;
        int zero = 1;
        for (int i = 0; i < link->sll_halen; i++)
            if (link->sll_addr[i] != 0) zero = 0;
        if (link->sll_halen > 0 && !zero) hardware_address(link->sll_addr, link->sll_halen, result, size);
#endif
    }
}

static void interface_addresses(Text *text, struct ifaddrs *list, const char *name)
{
    char address[INET6_ADDRSTRLEN];
    char broadcast[INET_ADDRSTRLEN];
    char number[16];
    for (struct ifaddrs *entry = list; entry; entry = entry->ifa_next)
    {
        if (!entry->ifa_name || strcmp(entry->ifa_name, name) != 0 || !entry->ifa_addr) continue;
        const char *version;
        if (entry->ifa_addr->sa_family == AF_INET)
        {
            if (!inet_ntop(AF_INET, &((const struct sockaddr_in *)entry->ifa_addr)->sin_addr, address, sizeof(address))) continue;
            version = "IPv4";
        }
        else if (entry->ifa_addr->sa_family == AF_INET6)
        {
            if (!inet_ntop(AF_INET6, &((const struct sockaddr_in6 *)entry->ifa_addr)->sin6_addr, address, sizeof(address))) continue;
            version = "IPv6";
        }
        else
            continue;
        broadcast[0] = 0;
        if (entry->ifa_addr->sa_family == AF_INET && (entry->ifa_flags & IFF_BROADCAST) && entry->ifa_broadaddr)
        {
            if (!inet_ntop(AF_INET, &((const struct sockaddr_in *)entry->ifa_broadaddr)->sin_addr, broadcast, sizeof(broadcast)))
                broadcast[0] = 0;
        }
        snprintf(number, sizeof(number), "%d", prefix_length(entry));
        text_field(text, address);
        text_field(text, broadcast);
        text_field(text, version);
        text_field(text, number);
    }
}

static int list_interfaces(Text *text)
{
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list) != 0) return 0;
    int sock = socket(AF_INET, SOCK_DGRAM, 0);
    int count = 0;
    char hardware[64];
    char number[16];

    // getifaddrs lists each address on its own, so each interface is written at its first entry
    for (struct ifaddrs *entry = list; entry; entry = entry->ifa_next)
    {
        if (!entry->ifa_name) continue;
        int seen = 0;
        for (struct ifaddrs *earlier = list; earlier != entry; earlier = earlier->ifa_next)
            if (earlier->ifa_name && strcmp(earlier->ifa_name, entry->ifa_name) == 0)
            {
                seen = 1;
                break;
            }
        if (seen) continue;

        int mtu = -1;
        if (sock >= 0)
        {
            struct ifreq request;
            memset(&request, 0, sizeof(request));
            strncpy(request.ifr_name, entry->ifa_name, IFNAMSIZ - 1);
            // macOS gives 0 for interfaces without one, which is reported as unknown
            if (ioctl(sock, SIOCGIFMTU, &request) == 0 && request.ifr_mtu > 0) mtu = request.ifr_mtu;
        }
        interface_hardware_address(list, entry->ifa_name, hardware, sizeof(hardware));
        snprintf(number, sizeof(number), "%d", mtu);

        if (count > 0) text_append(text, "\x1E", 1);
        text_add(text, entry->ifa_name);
        text_field(text, entry->ifa_name);
        text_field(text, hardware);
        text_field(text, (entry->ifa_flags & IFF_UP) && (entry->ifa_flags & IFF_RUNNING) ? "1" : "0");
        text_field(text, number);
        interface_addresses(text, list, entry->ifa_name);
        count++;
    }

    if (sock >= 0) close(sock);
    freeifaddrs(list);
    return 1;
}
#endif

int flighthost_network_interfaces_supported(void)
{
#ifdef FLIGHTHOST_NETWORK_POSIX
    return 1;
#else
    return 0;
#endif
}

int flighthost_network_interfaces(unsigned char *buffer, int capacity)
{
#ifdef FLIGHTHOST_NETWORK_POSIX
    Text text = {NULL, 0, 0, 0};
    if (!list_interfaces(&text) || text.failed)
    {
        free(text.data);
        return -1;
    }
    int length = (int)text.length;
    if (buffer && length < capacity)
    {
        if (length > 0) memcpy(buffer, text.data, (size_t)length);
        buffer[length] = 0;
    }
    free(text.data);
    return length;
#else
    (void)buffer;
    (void)capacity;
    return -1;
#endif
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_network_##name
#include <hl.h>

HL_PRIM bool HL_NAME(interfaces_supported_hl)(void) { return flighthost_network_interfaces_supported() != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, interfaces_supported_hl, _NO_ARG, interfaces_supported);
HL_PRIM int HL_NAME(interfaces_hl)(vbyte *buffer, int capacity)
{
    // Asking the adapters can take a moment, so let the collector run meanwhile
    hl_blocking(true);
    int result = flighthost_network_interfaces(buffer, capacity);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, interfaces_hl, _BYTES _I32, interfaces);
#endif
