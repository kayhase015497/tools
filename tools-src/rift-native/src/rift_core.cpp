// rift_core — 陸戰 FPS 的 C++ 擴充（2027-01-01 從太空戰的 battle_core 獨立出來）
#include <gdextension_interface.h>
#include <godot_cpp/godot.hpp>
#include "rift.hpp"
using namespace godot;
static void init(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(rift::RiftCore); }
static void fini(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT rift_core_init(GDExtensionInterfaceGetProcAddress a, const GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	GDExtensionBinding::InitObject o(a, l, r); o.register_initializer(init); o.register_terminator(fini); o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return o.init();
}
