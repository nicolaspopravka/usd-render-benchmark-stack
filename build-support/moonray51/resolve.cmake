# ASWF configs may already expose the lower-case spelling as an alias.
# Supply the other spelling directly, leaving package discovery to MoonRay.
function(moonray_resolve_alias package)
    string(TOLOWER "${package}" lower)
    set(source "${package}::${lower}")
    set(destination "${package}::${package}")
    if(TARGET "${source}" AND NOT TARGET "${destination}")
        get_target_property(real "${source}" ALIASED_TARGET)
        if(real)
            message(STATUS "MoonRay qualification: ${destination} -> ${real}")
            add_library("${destination}" ALIAS "${real}")
        endif()
    endif()
endfunction()
