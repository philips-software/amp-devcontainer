#include "decision.hpp"

// A decision with three conditions: only specific input vectors show that each condition
// independently affects the outcome (MC/DC).
int decide(bool a, bool b, bool c)
{
    if ((a && b) || c)
    {
        return 1;
    }

    return 0;
}

int never_called(int value)
{
    return value * 2;
}
