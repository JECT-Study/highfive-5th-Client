import { createBrowserRouter, Navigate, type RouteObject } from 'react-router';
import { BandInvitePage } from '../features/bands/pages/BandInvitePage';
import { NoticeListPage } from '../features/notices/pages/NoticeListPage';
import { TicketCompletePage } from '../features/tickets/pages/TicketCompletePage';
import { TicketConcertPage } from '../features/tickets/pages/TicketConcertPage';
import { NotFoundPage } from './NotFoundPage';
import { PendingLazyRoute, RouteFallback, RouteLoadError } from './RouteFallback';
import { routes } from './routes';

export const appRoutes: RouteObject[] = [
  { path: routes.home, element: <Navigate to={routes.notices} replace /> },
  { path: routes.notices, element: <NoticeListPage /> },
  { path: routes.bandInvite, caseSensitive: true, element: <BandInvitePage /> },
  { path: routes.invalidBandInvite, caseSensitive: true, element: <BandInvitePage /> },
  {
    path: routes.ticketPage,
    element: (
      <PendingLazyRoute>
        <TicketConcertPage />
      </PendingLazyRoute>
    ),
  },
  {
    path: routes.ticketApply,
    lazy: () =>
      import('../features/tickets/pages/TicketApplyPage').then((m) => ({
        Component: m.TicketApplyPage,
      })),
    hydrateFallbackElement: <RouteFallback />,
    errorElement: <RouteLoadError />,
  },
  {
    path: routes.ticketComplete,
    element: (
      <PendingLazyRoute>
        <TicketCompletePage />
      </PendingLazyRoute>
    ),
  },
  {
    path: routes.myTicket,
    lazy: () =>
      import('../features/tickets/pages/MyTicketPage').then((m) => ({
        Component: m.MyTicketPage,
      })),
    hydrateFallbackElement: <RouteFallback />,
    errorElement: <RouteLoadError />,
  },
  { path: routes.notFound, element: <NotFoundPage /> },
];

export const router = createBrowserRouter(appRoutes);
