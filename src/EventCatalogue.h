#ifndef AZEROTH_EVENTS_CATALOGUE_H
#define AZEROTH_EVENTS_CATALOGUE_H

#include "GameEventMgr.h"

namespace AzerothEvents
{
    struct EventMetadata
    {
        char const* group;
        char const* origin;
        uint16 parent;
        char const* children;
    };

    char Classify(uint16 id, GameEventData const& event);
    bool CanManage(uint16 id, GameEventData const& event);
    EventMetadata Describe(uint16 id, GameEventData const& event);
    char const* ManagementRestriction(uint16 id, GameEventData const& event);
    bool CanRestart(uint16 id, GameEventData const& event);
}

#endif
