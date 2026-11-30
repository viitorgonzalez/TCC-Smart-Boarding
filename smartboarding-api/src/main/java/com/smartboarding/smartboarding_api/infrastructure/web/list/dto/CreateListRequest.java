package com.smartboarding.smartboarding_api.infrastructure.web.list.dto;

import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;
import java.util.UUID;

/// [reason] é obrigatório só para criar a lista de hoje depois do horário
/// de fechamento da rota (abertura fora do horário).
public record CreateListRequest(@NotNull UUID routeId, @NotNull LocalDate date, String reason) {}
