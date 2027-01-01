pub struct Instance {
    inner: ash::Instance,
}

impl Instance {
    pub fn new(
        entry: &ash::Entry,
        backend_kind: &crate::typesystem::WaylandBackendKind,
        stderr: &mut util::OutputStream,
    ) -> Self {
        let layer_names = [
            #[cfg(debug_assertions)]
            c"VK_LAYER_KHRONOS_validation".as_ptr(),
        ];

        use crate::typesystem::*;
        let extension_names: &[*const core::ffi::c_char] = match backend_kind {
            WaylandBackendKind::Direct => &[],
            WaylandBackendKind::Headless => &[],
            WaylandBackendKind::Nested => &[
                ash::khr::surface::NAME.as_ptr(),
                ash::khr::wayland_surface::NAME.as_ptr(),
            ],
        };

        let application_info =
            ash::vk::ApplicationInfo::default().api_version(ash::vk::API_VERSION_1_3);

        let info = ash::vk::InstanceCreateInfo::default()
            .application_info(&application_info)
            .enabled_layer_names(&layer_names)
            .enabled_extension_names(extension_names);

        let inner = unsafe { entry.create_instance(&info, None) }
            .expect("failed to create vulkan instance");

        writeln!(stderr, "vulkan intsaced created");

        Self { inner }
    }
}

impl core::ops::Deref for Instance {
    type Target = ash::Instance;

    fn deref(&self) -> &Self::Target {
        &self.inner
    }
}

impl Drop for Instance {
    fn drop(&mut self) {
        unsafe {
            self.inner.destroy_instance(None);
        }
    }
}
