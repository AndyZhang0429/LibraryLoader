// Smoke test for the graphics stack: GLM math, a GLFW window and a Vulkan
// instance. It does not render anything; it only proves that the three packages
// are loaded, linked and usable together.
//
// The window is created hidden (GLFW_VISIBLE false) so the test can run without
// stealing focus.

#include <cstdio>
#include <cstdlib>
#include <vector>

#include <glm/glm.hpp>
#include <glm/gtc/matrix_transform.hpp>

#define GLFW_INCLUDE_VULKAN
#include <GLFW/glfw3.h>

namespace {

void fail(const char* what) {
    std::fprintf(stderr, "test_graphics: %s failed\n", what);
    std::exit(EXIT_FAILURE);
}

}  // namespace

int main() {
    // GLM: a translation applied to a point.
    const glm::mat4 model = glm::translate(glm::mat4(1.0f), glm::vec3(2.0f, 3.0f, 4.0f));
    const glm::vec4 point = model * glm::vec4(1.0f, 0.0f, 0.0f, 1.0f);
    std::printf("glm     : translate(2,3,4) * (1,0,0,1) = (%.1f, %.1f, %.1f, %.1f)\n",
                static_cast<double>(point.x), static_cast<double>(point.y),
                static_cast<double>(point.z), static_cast<double>(point.w));

    // GLFW: initialise and create a window that is usable for Vulkan.
    if (!glfwInit()) {
        fail("glfwInit");
    }
    std::printf("glfw    : %s\n", glfwGetVersionString());

    glfwWindowHint(GLFW_CLIENT_API, GLFW_NO_API);
    glfwWindowHint(GLFW_VISIBLE, GLFW_FALSE);
    GLFWwindow* window = glfwCreateWindow(800, 600, "test_graphics", nullptr, nullptr);
    if (window == nullptr) {
        // A headless session cannot create a window; the Vulkan part still runs.
        std::printf("glfw    : window unavailable (continuing without a surface)\n");
    }

    // Vulkan: create an instance with the surface extensions GLFW requires.
    uint32_t extension_count = 0;
    const char** extensions = glfwGetRequiredInstanceExtensions(&extension_count);
    if (extensions == nullptr) {
        extension_count = 0;
    }

    VkApplicationInfo app_info{};
    app_info.sType = VK_STRUCTURE_TYPE_APPLICATION_INFO;
    app_info.pApplicationName = "test_graphics";
    app_info.applicationVersion = VK_MAKE_VERSION(1, 0, 0);
    app_info.pEngineName = "LibraryLoader";
    app_info.engineVersion = VK_MAKE_VERSION(1, 0, 0);
    app_info.apiVersion = VK_API_VERSION_1_0;

    VkInstanceCreateInfo create_info{};
    create_info.sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO;
    create_info.pApplicationInfo = &app_info;
    create_info.enabledExtensionCount = extension_count;
    create_info.ppEnabledExtensionNames = extensions;

    VkInstance instance = VK_NULL_HANDLE;
    if (vkCreateInstance(&create_info, nullptr, &instance) != VK_SUCCESS) {
        if (window != nullptr) {
            glfwDestroyWindow(window);
        }
        glfwTerminate();
        fail("vkCreateInstance");
    }

    uint32_t api_version = VK_API_VERSION_1_0;
    auto enumerate_version = reinterpret_cast<PFN_vkEnumerateInstanceVersion>(
        vkGetInstanceProcAddr(instance, "vkEnumerateInstanceVersion"));
    if (enumerate_version != nullptr) {
        enumerate_version(&api_version);
    }
    std::printf("vulkan  : instance api %u.%u.%u\n",
                static_cast<unsigned>(VK_API_VERSION_MAJOR(api_version)),
                static_cast<unsigned>(VK_API_VERSION_MINOR(api_version)),
                static_cast<unsigned>(VK_API_VERSION_PATCH(api_version)));

    uint32_t device_count = 0;
    vkEnumeratePhysicalDevices(instance, &device_count, nullptr);
    std::vector<VkPhysicalDevice> devices(device_count);
    if (device_count > 0) {
        vkEnumeratePhysicalDevices(instance, &device_count, devices.data());
        std::printf("vulkan  : %u physical device(s)\n", static_cast<unsigned>(device_count));
    }
    for (uint32_t i = 0; i < device_count; ++i) {
        VkPhysicalDeviceProperties properties{};
        vkGetPhysicalDeviceProperties(devices[i], &properties);
        std::printf("  [%u] %s (api %u.%u.%u)\n",
                    static_cast<unsigned>(i),
                    properties.deviceName,
                    static_cast<unsigned>(VK_API_VERSION_MAJOR(properties.apiVersion)),
                    static_cast<unsigned>(VK_API_VERSION_MINOR(properties.apiVersion)),
                    static_cast<unsigned>(VK_API_VERSION_PATCH(properties.apiVersion)));
    }

    VkSurfaceKHR surface = VK_NULL_HANDLE;
    if (window != nullptr &&
        glfwCreateWindowSurface(instance, window, nullptr, &surface) == VK_SUCCESS) {
        std::printf("glfw    : window surface created\n");
        vkDestroySurfaceKHR(instance, surface, nullptr);
    } else if (window != nullptr) {
        std::printf("glfw    : window surface unavailable (continuing)\n");
    }

    vkDestroyInstance(instance, nullptr);
    if (window != nullptr) {
        glfwDestroyWindow(window);
    }
    glfwTerminate();

    std::printf("test_graphics: OK\n");
    return EXIT_SUCCESS;
}
