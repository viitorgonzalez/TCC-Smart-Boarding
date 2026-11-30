package com.smartboarding.smartboarding_api.domain.notification.port.in;

import com.smartboarding.smartboarding_api.domain.notification.entity.Notification;

import java.util.UUID;

public interface PublishNotificationUseCase {
    Notification publish(String title, String body, UUID routeId, Integer durationHours, UUID authorId);

    /**
     * Ação do trajeto: grava o aviso para a rota (mural) e manda push só para os
     * inscritos ativos da lista. Transação própria (REQUIRES_NEW): a ação do trajeto
     * já gravada não é desfeita se o aviso falhar.
     */
    Notification publishForList(String title, String body,
                                com.smartboarding.smartboarding_api.domain.list.entity.DailyList list,
                                Integer durationHours);

    void deleteAll(java.util.List<UUID> ids);
}
