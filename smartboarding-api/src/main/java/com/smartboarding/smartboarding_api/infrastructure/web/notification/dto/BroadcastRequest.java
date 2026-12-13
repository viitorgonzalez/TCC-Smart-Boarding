package com.smartboarding.smartboarding_api.infrastructure.web.notification.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.util.UUID;

public record BroadcastRequest(
        @NotBlank(message = "title can't be empty") @Size(max = 150) String title,
        @NotBlank(message = "body can't be empty") String body,
        UUID routeId,
        @Positive Integer durationHours
) {}
