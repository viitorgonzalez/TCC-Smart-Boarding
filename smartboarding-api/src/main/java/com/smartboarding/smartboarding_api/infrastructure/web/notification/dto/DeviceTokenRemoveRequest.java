package com.smartboarding.smartboarding_api.infrastructure.web.notification.dto;

import jakarta.validation.constraints.NotBlank;

/** Logout de um aparelho: remove só este token da conta. */
public record DeviceTokenRemoveRequest(
        @NotBlank(message = "token can't be empty") String token
) {}
